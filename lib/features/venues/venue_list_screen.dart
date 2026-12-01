import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/models/venue.dart';
import 'package:venue_vendor_finder/data/services/local_data_service.dart';
import 'package:venue_vendor_finder/features/map/location_picker_screen.dart';
import 'package:venue_vendor_finder/features/venues/venue_detail_screen.dart';

class VenueListScreen extends StatefulWidget {
  const VenueListScreen({super.key});

  @override
  State<VenueListScreen> createState() => _VenueListScreenState();
}

class _VenueListScreenState extends State<VenueListScreen> {
  final _service = LocalDataService();
  final _searchController = TextEditingController();

  late Future<List<Venue>> _venuesFuture;

  String _query = '';
  String _selectedCity = 'ALL';

  static const List<String> _cityFilters = [
    'ALL',
    'Butuan City',
    'Cabadbaran City',
    'Bayugan City',
    'Surigao City',
    'Bislig City',
    'Tandag City',
  ];

  @override
  void initState() {
    super.initState();
    _venuesFuture = _service.loadVenues();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================================
  // RELOAD VENUES
  // ==========================================================

  Future<void> _reloadVenues() async {
    if (!mounted) return;

    final future = _service.loadVenues();

    setState(() {
      _venuesFuture = future;
    });

    try {
      await future;
    } catch (_) {
      // FutureBuilder handles the error.
    }
  }

  void _clearFilters() {
    _searchController.clear();

    setState(() {
      _query = '';
      _selectedCity = 'ALL';
    });
  }

  // ==========================================================
  // VENUE TYPE LABEL
  // ==========================================================

  String _primaryTypeLabel(Venue venue) {
    if (venue.venueTypes.isEmpty) {
      return 'Event Venue';
    }

    return venue.venueTypes.first
        .split('_')
        .map(
          (w) => w.isEmpty
              ? ''
              : '${w[0].toUpperCase()}'
                  '${w.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  IconData _iconForVenue(Venue venue) {
    final joined = venue.venueTypes.join(' ').toLowerCase();

    if (joined.contains('resort') || joined.contains('pool')) {
      return Icons.pool_outlined;
    }

    if (joined.contains('hotel')) {
      return Icons.hotel_outlined;
    }

    if (joined.contains('garden') || joined.contains('outdoor')) {
      return Icons.park_outlined;
    }

    if (joined.contains('convention') || joined.contains('hall')) {
      return Icons.meeting_room_outlined;
    }

    if (joined.contains('beach')) {
      return Icons.beach_access_outlined;
    }

    return Icons.apartment_outlined;
  }

  Color _accentForVenue(Venue venue) {
    final joined = venue.venueTypes.join(' ').toLowerCase();

    if (joined.contains('resort') || joined.contains('pool')) {
      return const Color(0xFF0369A1);
    }

    if (joined.contains('hotel')) {
      return const Color(0xFF7C3AED);
    }

    if (joined.contains('garden') || joined.contains('outdoor')) {
      return const Color(0xFF047857);
    }

    if (joined.contains('convention') || joined.contains('hall')) {
      return const Color(0xFFB45309);
    }

    return AppTheme.primary;
  }

  // ==========================================================
  // ORIGINAL VENUE SUBMISSION PROCESS
  // ==========================================================

  Future<void> _openListVenueDialog() async {
    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ListVenueDialog(service: _service),
    );

    if (created == true && mounted) {
      _reloadVenues();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your venue was submitted for admin approval. '
            'It will appear in the directory and map once approved.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ==========================================================
  // MAIN RESPONSIVE VENUE DIRECTORY
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: FutureBuilder<List<Venue>>(
        future: _venuesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppTheme.primary,
              ),
            );
          }

          if (snapshot.hasError) {
            return _buildErrorState(snapshot.error);
          }

          final allVenues = snapshot.data ?? <Venue>[];
          final q = _query.trim().toLowerCase();

          final filtered = allVenues.where((venue) {
            final matchesCity =
                _selectedCity == 'ALL' ||
                venue.city.trim().toLowerCase() ==
                    _selectedCity.trim().toLowerCase();

            final matchesQuery =
                q.isEmpty ||
                venue.name.toLowerCase().contains(q) ||
                venue.city.toLowerCase().contains(q) ||
                venue.province.toLowerCase().contains(q) ||
                venue.venueTypes.any(
                  (type) =>
                      type.toLowerCase().contains(q) ||
                      type
                          .replaceAll('_', ' ')
                          .toLowerCase()
                          .contains(q),
                ) ||
                (venue.description ?? '').toLowerCase().contains(q);

            return matchesCity && matchesQuery;
          }).toList();

          return RefreshIndicator(
            onRefresh: _reloadVenues,
            color: AppTheme.primary,
            backgroundColor: AppTheme.surface,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Prevent invalid constraints during resizing.
                if (!constraints.maxWidth.isFinite ||
                    constraints.maxWidth < 100 ||
                    constraints.maxHeight < 60) {
                  return const SizedBox.shrink();
                }

                final isWide = constraints.maxWidth >= 900;
                final horizontalPadding = isWide ? 28.0 : 16.0;

                final crossAxisCount = constraints.maxWidth >= 1200
                    ? 3
                    : constraints.maxWidth >= 700
                        ? 2
                        : 1;

                const gridSpacing = 16.0;

                final cardWidth =
                    (constraints.maxWidth -
                        horizontalPadding * 2 -
                        gridSpacing * (crossAxisCount - 1)) /
                    crossAxisCount;

                // Uniform 3:2 photo dimensions.
                final photoHeight = cardWidth * (2 / 3);

                final textScale =
                    (MediaQuery.textScalerOf(context).scale(14) / 14)
                        .clamp(1.0, 4.0)
                        .toDouble();

                final cardHeight = photoHeight + 245 * textScale;

                return CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          20,
                          horizontalPadding,
                          12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildDirectoryHeader(
                              isWide: isWide,
                              total: allVenues.length,
                            ),
                            const SizedBox(height: 18),
                            _buildSearchField(),
                            const SizedBox(height: 12),
                            _buildCityFilters(),
                            const SizedBox(height: 12),
                            _buildResultsHeader(
                              filtered.length,
                              allVenues.length,
                            ),
                          ],
                        ),
                      ),
                    ),

                    if (filtered.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _buildEmptyState(),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          4,
                          horizontalPadding,
                          24,
                        ),
                        sliver: SliverGrid(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final venue = filtered[index];

                              return _VenueCard(
                                venue: venue,
                                photoHeight: photoHeight,
                                accentColor: _accentForVenue(venue),
                                icon: _iconForVenue(venue),
                                typeLabel: _primaryTypeLabel(venue),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => VenueDetailScreen(
                                        venue: venue,
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                            childCount: filtered.length,
                          ),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: crossAxisCount,
                            mainAxisSpacing: gridSpacing,
                            crossAxisSpacing: gridSpacing,
                            mainAxisExtent: cardHeight,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  // ==========================================================
  // DIRECTORY HEADER
  // ==========================================================

  Widget _buildDirectoryHeader({
    required bool isWide,
    required int total,
  }) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'DISCOVER LOCAL EVENT SPACES',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
            color: AppTheme.accent,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Caraga Event Venues',
          style: TextStyle(
            fontSize: isWide ? 29 : 23,
            fontWeight: FontWeight.w800,
            color: AppTheme.textDark,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '$total resorts, halls & event spaces across Region XIII',
          style: const TextStyle(
            fontSize: 12.5,
            color: AppTheme.textMuted,
            height: 1.4,
          ),
        ),
      ],
    );

    final action = ElevatedButton.icon(
      onPressed: _openListVenueDialog,
      icon: const Icon(
        Icons.add_location_alt_rounded,
        size: 19,
      ),
      label: const Text('List Your Venue'),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 12,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: AppTheme.mediumRadius,
        ),
      ),
    );

    return Container(
      padding: EdgeInsets.all(isWide ? 24 : 16),
      decoration: BoxDecoration(
        gradient: AppTheme.softGradient,
        borderRadius: AppTheme.largeRadius,
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.softShadow,
      ),
      child: isWide
          ? Row(
              children: [
                Expanded(child: content),
                const SizedBox(width: 20),
                action,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                content,
                const SizedBox(height: 15),
                action,
              ],
            ),
    );
  }

  // ==========================================================
  // SEARCH FIELD
  // ==========================================================

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: AppTheme.mediumRadius,
        boxShadow: AppTheme.softShadow,
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() => _query = value);
        },
        style: const TextStyle(
          fontSize: 14,
          color: AppTheme.textDark,
        ),
        decoration: InputDecoration(
          hintText: 'Search venue, city, or venue type...',
          hintStyle: const TextStyle(
            fontSize: 13,
            color: AppTheme.textMuted,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppTheme.primary,
            size: 22,
          ),
          suffixIcon: _query.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                )
              : null,
          filled: true,
          fillColor: AppTheme.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 15,
          ),
          enabledBorder: const OutlineInputBorder(
            borderRadius: AppTheme.mediumRadius,
            borderSide: BorderSide(color: AppTheme.border),
          ),
          focusedBorder: const OutlineInputBorder(
            borderRadius: AppTheme.mediumRadius,
            borderSide: BorderSide(
              color: AppTheme.primary,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // CITY FILTERS
  // ==========================================================

  Widget _buildCityFilters() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final city in _cityFilters)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(
                  city == 'ALL' ? 'All Cities' : city,
                ),
                avatar: Icon(
                  city == 'ALL'
                      ? Icons.apps_rounded
                      : Icons.location_on_outlined,
                  size: 16,
                  color: _selectedCity == city
                      ? Colors.white
                      : AppTheme.primary,
                ),
                selected: _selectedCity == city,
                showCheckmark: false,
                onSelected: (_) {
                  setState(() => _selectedCity = city);
                },
                selectedColor: AppTheme.primary,
                backgroundColor: AppTheme.surface,
                surfaceTintColor: Colors.transparent,
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _selectedCity == city
                      ? Colors.white
                      : AppTheme.textBody,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                side: BorderSide(
                  color: _selectedCity == city
                      ? AppTheme.primary
                      : AppTheme.border,
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppTheme.pillRadius,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==========================================================
  // RESULTS HEADER
  // ==========================================================

  Widget _buildResultsHeader(int filtered, int total) {
    return Row(
      children: [
        const Icon(
          Icons.apartment_outlined,
          size: 17,
          color: AppTheme.primary,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            '$filtered of $total venues',
            style: const TextStyle(
              color: AppTheme.textBody,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),

        if (_query.isNotEmpty || _selectedCity != 'ALL')
          TextButton(
            onPressed: _clearFilters,
            child: const Text(
              'Clear filters',
              style: TextStyle(fontSize: 12),
            ),
          )
        else
          IconButton(
            tooltip: 'Refresh venues',
            onPressed: _reloadVenues,
            icon: const Icon(
              Icons.refresh_rounded,
              size: 20,
              color: AppTheme.primary,
            ),
          ),
      ],
    );
  }

  // ==========================================================
  // ERROR STATE
  // ==========================================================

  Widget _buildErrorState(Object? error) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 48,
              color: AppTheme.textMuted,
            ),
            const SizedBox(height: 14),
            const Text(
              'Could not load venues',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _reloadVenues,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // EMPTY SEARCH STATE
  // ==========================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: AppTheme.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_off_rounded,
                color: AppTheme.primary,
                size: 35,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'No venues found',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Try another keyword or city.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _clearFilters,
              child: const Text('Clear filters'),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// PREMIUM VENUE CARD
// UNIFORM 3:2 PHOTO AND FULLSCREEN VIEWER
// ============================================================

class _VenueCard extends StatelessWidget {
  final Venue venue;
  final Color accentColor;
  final IconData icon;
  final String typeLabel;
  final double photoHeight;
  final VoidCallback onTap;

  const _VenueCard({
    required this.venue,
    required this.accentColor,
    required this.icon,
    required this.typeLabel,
    required this.photoHeight,
    required this.onTap,
  });

  // ==========================================================
  // FALLBACK PHOTO
  // ==========================================================

  Widget _buildFallbackBanner() {
    return Container(
      width: double.infinity,
      height: photoHeight,
      decoration: const BoxDecoration(
        gradient: AppTheme.softGradient,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: accentColor,
                size: 38,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'No photo available',
              style: TextStyle(
                fontSize: 11,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // FULLSCREEN ORIGINAL PHOTO VIEWER
  // ==========================================================

  void _openFullPhoto(
    BuildContext context,
    String imageUrl,
  ) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) {
        final screenSize = MediaQuery.sizeOf(dialogContext);

        return Dialog(
          backgroundColor: AppTheme.primaryDark,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          shape: const RoundedRectangleBorder(
            borderRadius: AppTheme.largeRadius,
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: 1000,
            height: screenSize.height * 0.80,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 10, 8, 10),
                  decoration: const BoxDecoration(
                    gradient: AppTheme.primaryGradient,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.image_outlined,
                        color: AppTheme.gold,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              venue.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Original venue photo',
                              style: TextStyle(
                                color: Color(0xFFB5D8CC),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close photo',
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

                // Original uncropped image.
                Expanded(
                  child: ColoredBox(
                    color: const Color(0xFF091D19),
                    child: InteractiveViewer(
                      minScale: 1,
                      maxScale: 5,
                      panEnabled: true,
                      scaleEnabled: true,
                      child: SizedBox.expand(
                        child: Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          alignment: Alignment.center,
                          filterQuality: FilterQuality.high,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;

                            return const Center(
                              child: CircularProgressIndicator(
                                color: AppTheme.primaryLight,
                              ),
                            );
                          },
                          errorBuilder: (_, _, _) {
                            return const Center(
                              child: Text(
                                'Unable to load photo',
                                style: TextStyle(
                                  color: Colors.white70,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),

                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.zoom_in_rounded,
                        color: AppTheme.gold,
                        size: 18,
                      ),
                      SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          'Pinch or scroll to zoom the photo',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFB5D8CC),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==========================================================
  // UNIFORM 3:2 VENUE PHOTO
  // ==========================================================

  Widget _buildVenuePhoto(
    BuildContext context,
    String? resolvedUrl,
  ) {
    if (resolvedUrl == null || resolvedUrl.trim().isEmpty) {
      return _buildFallbackBanner();
    }

    return SizedBox(
      width: double.infinity,
      height: photoHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: AppTheme.surfaceContainer,
            child: Image.network(
              resolvedUrl,
              width: double.infinity,
              height: photoHeight,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.medium,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;

                return const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: AppTheme.primary,
                      strokeWidth: 2,
                    ),
                  ),
                );
              },
              errorBuilder: (_, _, _) => _buildFallbackBanner(),
            ),
          ),

          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                height: 60,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x33000000),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),

          Positioned(
            top: 10,
            right: 10,
            child: Material(
              color: const Color(0xC9033B35),
              borderRadius: AppTheme.smallRadius,
              child: IconButton(
                tooltip: 'View full photo',
                onPressed: () {
                  _openFullPhoto(context, resolvedUrl);
                },
                icon: const Icon(
                  Icons.fullscreen_rounded,
                  color: Colors.white,
                  size: 23,
                ),
                constraints: const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
                padding: const EdgeInsets.all(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // DIRECTORY LISTING BADGE
  //
  // Replaces the previous verification badge.
  // Indicates directory inclusion only.
  // Does not imply official certification or accreditation.
  // ==========================================================

  Widget _buildListingBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.primaryLight,
        borderRadius: AppTheme.pillRadius,
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.location_on_outlined,
            color: AppTheme.primary,
            size: 12,
          ),
          SizedBox(width: 4),
          Text(
            'Listed in Caraga',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // VENUE CARD CONTENT
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final priceText = venue.priceRange.trim();
    final descText = (venue.description ?? '').trim();

    final resolvedUrl = LocalDataService.resolveImageUrl(
      venue.imageUrl,
    );

    // Neutral description without claiming availability.
    final description = descText.isNotEmpty
        ? descText
        : 'Local event venue listed in the Caraga directory.';

    return Container(
      decoration: AppTheme.premiumCard(
        color: AppTheme.surface,
        radius: 20,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildVenuePhoto(context, resolvedUrl),

              const Divider(
                height: 1,
                thickness: 1,
                color: AppTheme.borderLight,
              ),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Venue type and neutral directory badge.
                      Wrap(
                        spacing: 8,
                        runSpacing: 5,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            typeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: accentColor,
                            ),
                          ),
                          _buildListingBadge(),
                        ],
                      ),

                      const SizedBox(height: 8),

                      // VENUE NAME
                      Text(
                        venue.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textDark,
                          height: 1.25,
                        ),
                      ),

                      const SizedBox(height: 5),

                      // VENUE DESCRIPTION
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: AppTheme.textMuted,
                        ),
                      ),

                      const SizedBox(height: 10),

                      // ORIGINAL CAPACITY
                      Row(
                        children: [
                          const Icon(
                            Icons.groups_outlined,
                            size: 17,
                            color: AppTheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${venue.capacity} pax capacity',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textBody,
                              ),
                            ),
                          ),
                        ],
                      ),

                      // ORIGINAL PRICE RANGE
                      if (priceText.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.payments_outlined,
                              size: 17,
                              color: AppTheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                priceText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],

                      const Spacer(),

                      const Divider(
                        height: 12,
                        color: AppTheme.borderLight,
                      ),

                      // LOCATION AND DETAILS BUTTON
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            color: AppTheme.primary,
                            size: 16,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '${venue.city}, ${venue.province}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textBody,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: const BoxDecoration(
                              color: AppTheme.primaryLight,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.arrow_forward_rounded,
                              color: AppTheme.primary,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// LIST YOUR VENUE DIALOG
// ORIGINAL BACKEND SUBMISSION PROCESS RETAINED
// ============================================================

class _ListVenueDialog extends StatefulWidget {
  final LocalDataService service;

  const _ListVenueDialog({
    required this.service,
  });

  @override
  State<_ListVenueDialog> createState() => _ListVenueDialogState();
}

class _ListVenueDialogState extends State<_ListVenueDialog> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _capacityCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  final _imagePicker = ImagePicker();

  String _city = 'Butuan City';
  String _venueType = 'Function Hall';

  LatLng? _pinnedLocation;

  Uint8List? _pickedImageBytes;
  String? _pickedImageName;

  bool _submitting = false;
  bool _pickingImage = false;

  String? _error;

  bool get _busy => _submitting || _pickingImage;

  // ==========================================================
  // CARAGA CITIES AND PROVINCES
  // ==========================================================

  static const Map<String, String> _cityProvinces = {
    'Butuan City': 'Agusan del Norte',
    'Cabadbaran City': 'Agusan del Norte',
    'Bayugan City': 'Agusan del Sur',
    'Surigao City': 'Surigao del Norte',
    'Bislig City': 'Surigao del Sur',
    'Tandag City': 'Surigao del Sur',
  };

  static const Map<String, LatLng> _cityCenters = {
    'Butuan City': LatLng(8.9475, 125.5406),
    'Cabadbaran City': LatLng(9.1228, 125.5356),
    'Bayugan City': LatLng(8.7144, 125.7481),
    'Surigao City': LatLng(9.7890, 125.4950),
    'Bislig City': LatLng(8.2111, 126.3222),
    'Tandag City': LatLng(9.0786, 126.1986),
  };

  static const List<String> _venueTypes = [
    'Function Hall',
    'Resort & Pool',
    'Garden Venue',
    'Hotel Ballroom',
    'Convention Center',
    'Beachfront Venue',
    'Private Events Place',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _capacityCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    _phoneCtrl.dispose();

    super.dispose();
  }

  // ==========================================================
  // PHOTO PICKER
  // ==========================================================

  Future<void> _pickImage() async {
    if (_busy) return;

    setState(() {
      _pickingImage = true;
      _error = null;
    });

    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );

      if (picked == null) return;

      final bytes = await picked.readAsBytes();

      if (!mounted) return;

      setState(() {
        _pickedImageBytes = bytes;
        _pickedImageName = picked.name;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'Could not select photo: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _pickingImage = false;
        });
      }
    }
  }

  // ==========================================================
  // ORIGINAL MAP LOCATION PICKER
  // ==========================================================

  Future<void> _pickLocationOnMap() async {
    if (_busy) return;

    final startPoint =
        _pinnedLocation ??
        (_cityCenters[_city] ?? const LatLng(8.9475, 125.5406));

    final picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialPoint: startPoint,
          initialCity: _city,
        ),
      ),
    );

    if (picked != null && mounted) {
      setState(() {
        _pinnedLocation = picked;
      });
    }
  }

  // ==========================================================
  // ORIGINAL VENUE SUBMISSION FOR ADMIN APPROVAL
  // ==========================================================

  Future<void> _submit() async {
    if (_busy) return;

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      String? uploadedImageUrl;

      // Original image upload API.
      if (_pickedImageBytes != null) {
        uploadedImageUrl = await widget.service.uploadImage(
          bytes: _pickedImageBytes!,
          filename: _pickedImageName ?? 'venue.jpg',
          entityType: 'venue',
        );
      }

      if (!mounted) return;

      // Original default capacity retained.
      final cap =
          int.tryParse(_capacityCtrl.text.trim()) ?? 50;

      // Original backend venue creation API.
      // New submissions still require admin approval.
      await widget.service.createVenue(
        name: _nameCtrl.text.trim(),
        city: _city,
        province: _cityProvinces[_city] ?? 'Agusan del Norte',
        address: _addressCtrl.text.trim(),
        capacity: cap,
        priceRange: _priceCtrl.text.trim(),
        venueTypes: [_venueType],
        description: _descCtrl.text.trim(),
        contactNumber: _phoneCtrl.text.trim(),
        imageUrl: uploadedImageUrl,
        latitude: _pinnedLocation?.latitude,
        longitude: _pinnedLocation?.longitude,
      );

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  // ==========================================================
  // INPUT DECORATION
  // ==========================================================

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    String? helper,
    IconData? icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      hintStyle: const TextStyle(
        fontSize: 12,
        color: AppTheme.textMuted,
      ),
      labelStyle: const TextStyle(
        fontSize: 12.5,
        color: AppTheme.textBody,
      ),
      prefixIcon: icon == null
          ? null
          : Icon(
              icon,
              size: 19,
              color: AppTheme.primary,
            ),
      filled: true,
      fillColor: AppTheme.surfaceSoft,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      border: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(color: AppTheme.border),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(color: AppTheme.border),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(
          color: AppTheme.primary,
          width: 1.5,
        ),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: AppTheme.mediumRadius,
        borderSide: BorderSide(color: AppTheme.danger),
      ),
    );
  }

  Widget _sectionLabel(
    String label,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(
            icon,
            size: 17,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.primary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // PHOTO UPLOAD PREVIEW
  // ==========================================================

  Widget _buildPhotoPicker() {
    if (_pickedImageBytes != null) {
      return Container(
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainerLow,
          borderRadius: AppTheme.mediumRadius,
          border: Border.all(color: AppTheme.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: double.infinity,
              height: 220,
              color: AppTheme.surfaceContainer,
              child: Image.memory(
                _pickedImageBytes!,
                width: double.infinity,
                height: 220,
                fit: BoxFit.contain,
                alignment: Alignment.center,
                errorBuilder: (_, _, _) {
                  return const Center(
                    child: Text('Photo preview unavailable'),
                  );
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.image_outlined,
                        size: 17,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _pickedImageName ?? 'Venue photo',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.textBody,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 4),

                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: _busy ? null : _pickImage,
                        icon: const Icon(
                          Icons.edit_outlined,
                          size: 16,
                        ),
                        label: const Text('Change photo'),
                      ),

                      TextButton.icon(
                        onPressed: _busy
                            ? null
                            : () {
                                setState(() {
                                  _pickedImageBytes = null;
                                  _pickedImageName = null;
                                });
                              },
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 16,
                        ),
                        label: const Text('Remove'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.danger,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Material(
      color: AppTheme.surfaceContainerLow,
      borderRadius: AppTheme.mediumRadius,
      child: InkWell(
        onTap: _busy ? null : _pickImage,
        borderRadius: AppTheme.mediumRadius,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: AppTheme.mediumRadius,
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            children: [
              if (_pickingImage)
                const CircularProgressIndicator(
                  color: AppTheme.primary,
                )
              else
                const Icon(
                  Icons.add_photo_alternate_outlined,
                  color: AppTheme.primary,
                  size: 32,
                ),

              const SizedBox(height: 8),

              const Text(
                'Add venue photo',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primary,
                ),
              ),

              const SizedBox(height: 5),

              const Text(
                'Optional — select a photo from your gallery',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // ADMIN APPROVAL NOTICE
  // Approval is for directory publication only.
  // ==========================================================

  Widget _buildApprovalNotice() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: AppTheme.primaryLight,
        borderRadius: AppTheme.mediumRadius,
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.pending_actions_rounded,
            color: AppTheme.primary,
            size: 20,
          ),
          SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Admin approval required',
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Your venue will appear in the directory '
                  'and map after it has been approved '
                  'by the administrator.',
                  style: TextStyle(
                    color: AppTheme.textBody,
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
  // RESPONSIVE CAPACITY AND PRICE FIELDS
  // ==========================================================

  Widget _buildCapacityAndPriceFields() {
    final capacityField = TextFormField(
      controller: _capacityCtrl,
      enabled: !_busy,
      keyboardType: TextInputType.number,
      decoration: _fieldDecoration(
        label: 'Capacity (pax)',
        hint: 'e.g. 150',
      ),
      validator: (value) {
        final text = (value ?? '').trim();

        // Empty capacity retains the original default.
        if (text.isEmpty) return null;

        final number = int.tryParse(text);

        if (number == null || number <= 0) {
          return 'Enter a valid capacity';
        }

        return null;
      },
    );

    final priceField = TextFormField(
      controller: _priceCtrl,
      enabled: !_busy,
      decoration: _fieldDecoration(
        label: 'Price Range',
        hint: 'e.g. ₱5,000 - ₱12,000',
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 380) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              capacityField,
              const SizedBox(height: 12),
              priceField,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: capacityField),
            const SizedBox(width: 12),
            Expanded(child: priceField),
          ],
        );
      },
    );
  }

  // ==========================================================
  // PREMIUM VENUE SUBMISSION DIALOG
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final province = _cityProvinces[_city] ?? 'Agusan del Norte';

    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 24,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: AppTheme.extraLargeRadius,
        ),

        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: const BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: AppTheme.mediumRadius,
              ),
              child: const Icon(
                Icons.add_location_alt_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SHOWCASE YOUR EVENT SPACE',
                    style: TextStyle(
                      color: AppTheme.accent,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'List Your Venue',
                    style: TextStyle(
                      fontSize: 19,
                      color: AppTheme.textDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        content: SizedBox(
          width: 490,
          child: SingleChildScrollView(
            child: AbsorbPointer(
              absorbing: _busy,
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Help Caraga event organizers discover '
                      'your venue through the directory and map.',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 16),

                    _buildApprovalNotice(),

                    const SizedBox(height: 20),

                    // VENUE PHOTO
                    _sectionLabel(
                      'VENUE PHOTO',
                      Icons.photo_outlined,
                    ),

                    _buildPhotoPicker(),

                    const SizedBox(height: 20),

                    // VENUE INFORMATION
                    _sectionLabel(
                      'VENUE INFORMATION',
                      Icons.apartment_outlined,
                    ),

                    TextFormField(
                      controller: _nameCtrl,
                      enabled: !_busy,
                      decoration: _fieldDecoration(
                        label: 'Venue Name *',
                        hint: 'e.g. Balanghai Garden Pavilion',
                        icon: Icons.business_outlined,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your venue name';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 12),

                    // VENUE TYPE
                    DropdownButtonFormField<String>(
                      initialValue: _venueType,
                      isExpanded: true,
                      dropdownColor: AppTheme.surface,
                      borderRadius: AppTheme.mediumRadius,
                      decoration: _fieldDecoration(
                        label: 'Venue Type *',
                        icon: Icons.category_outlined,
                      ),
                      items: _venueTypes.map((type) {
                        return DropdownMenuItem<String>(
                          value: type,
                          child: Text(
                            type,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        );
                      }).toList(),
                      onChanged: _busy
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() {
                                  _venueType = value;
                                });
                              }
                            },
                    ),

                    const SizedBox(height: 20),

                    // VENUE LOCATION
                    _sectionLabel(
                      'VENUE LOCATION',
                      Icons.location_on_outlined,
                    ),

                    DropdownButtonFormField<String>(
                      initialValue: _city,
                      isExpanded: true,
                      dropdownColor: AppTheme.surface,
                      borderRadius: AppTheme.mediumRadius,
                      decoration: _fieldDecoration(
                        label: 'Caraga City *',
                        helper: 'Province: $province',
                        icon: Icons.location_city_outlined,
                      ),
                      items: _cityProvinces.keys.map((city) {
                        return DropdownMenuItem<String>(
                          value: city,
                          child: Text(
                            city,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        );
                      }).toList(),
                      onChanged: _busy
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() {
                                  // Clear the old pin when changing city.
                                  if (_city != value) {
                                    _pinnedLocation = null;
                                  }

                                  _city = value;
                                });
                              }
                            },
                    ),

                    const SizedBox(height: 12),

                    // ORIGINAL MAP LOCATION PICKER
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _pickLocationOnMap,
                      icon: Icon(
                        _pinnedLocation == null
                            ? Icons.add_location_alt_outlined
                            : Icons.check_circle_rounded,
                        color: _pinnedLocation == null
                            ? AppTheme.primary
                            : AppTheme.success,
                      ),
                      label: Text(
                        _pinnedLocation == null
                            ? 'Pin Exact Location on Map (Optional)'
                            : 'Location pinned — Tap to change',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),

                    if (_pinnedLocation != null) ...[
                      const SizedBox(height: 7),
                      Text(
                        'Latitude: '
                        '${_pinnedLocation!.latitude.toStringAsFixed(4)}'
                        ' • Longitude: '
                        '${_pinnedLocation!.longitude.toStringAsFixed(4)}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppTheme.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),

                    // VENUE ADDRESS
                    TextFormField(
                      controller: _addressCtrl,
                      enabled: !_busy,
                      decoration: _fieldDecoration(
                        label: 'Street / Barangay Address',
                        hint: 'e.g. Brgy. Libertad, Butuan City',
                        icon: Icons.location_on_outlined,
                      ),
                    ),

                    const SizedBox(height: 20),

                    // CAPACITY AND PRICING
                    _sectionLabel(
                      'CAPACITY & PRICING',
                      Icons.payments_outlined,
                    ),

                    _buildCapacityAndPriceFields(),

                    const SizedBox(height: 20),

                    // ABOUT AND CONTACT INFORMATION
                    _sectionLabel(
                      'ABOUT & CONTACT INFORMATION',
                      Icons.info_outline_rounded,
                    ),

                    TextFormField(
                      controller: _descCtrl,
                      enabled: !_busy,
                      maxLines: 3,
                      decoration: _fieldDecoration(
                        label: 'About Your Venue',
                        hint: 'Describe amenities, parking, '
                            'aircon, or inclusions...',
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _phoneCtrl,
                      enabled: !_busy,
                      keyboardType: TextInputType.phone,
                      decoration: _fieldDecoration(
                        label: 'Contact Number',
                        hint: '09XX XXX XXXX',
                        icon: Icons.phone_outlined,
                      ),
                    ),

                    // ERROR MESSAGE
                    if (_error != null) ...[
                      const SizedBox(height: 14),

                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: const BoxDecoration(
                          color: AppTheme.dangerLight,
                          borderRadius: AppTheme.smallRadius,
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: AppTheme.danger,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],

                    // SUBMISSION LOADING STATE
                    if (_submitting) ...[
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(
                        color: AppTheme.primary,
                        backgroundColor: AppTheme.primaryLight,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Submitting your venue...',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),

        actions: [
          TextButton(
            onPressed: _busy
                ? null
                : () {
                    Navigator.of(context).pop(false);
                  },
            child: const Text('Cancel'),
          ),

          ElevatedButton(
            onPressed: _busy ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.primary,
                    ),
                  )
                : const Text('Submit for Approval'),
          ),
        ],
      ),
    );
  }
}