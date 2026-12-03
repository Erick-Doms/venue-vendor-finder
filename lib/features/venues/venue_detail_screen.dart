import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/models/venue.dart';
import 'package:venue_vendor_finder/data/services/local_data_service.dart';
import 'package:venue_vendor_finder/features/reviews/reviews_section.dart';
import 'package:venue_vendor_finder/features/home/home_screen.dart';

class VenueDetailScreen extends StatefulWidget {
  final Venue venue;

  const VenueDetailScreen({
    super.key,
    required this.venue,
  });

  @override
  State<VenueDetailScreen> createState() =>
      _VenueDetailScreenState();
}

class _VenueDetailScreenState
    extends State<VenueDetailScreen> {

  Venue get venue => widget.venue;

  // ==========================================================
  // CONTACT INFORMATION SCROLL TARGET
  // ==========================================================

  final GlobalKey _contactSectionKey = GlobalKey();

  String get _phone =>
      (venue.contactNumber ?? '').trim();

  String get _location =>
      '${venue.city}, ${venue.province}';

  String get _address {
    final address = (venue.address ?? '').trim();

    return address.isNotEmpty
        ? address
        : _location;
  }

  String get _price {
    final price = venue.priceRange.trim();

    return price.isNotEmpty
        ? price
        : 'Rates upon inquiry';
  }

  String get _status => venue.isActive
      ? 'Listed in Caraga'
      : 'Inactive Listing';

  bool get _hasCoordinates =>
      venue.latitude.isFinite &&
      venue.longitude.isFinite &&
      venue.latitude >= -90 &&
      venue.latitude <= 90 &&
      venue.longitude >= -180 &&
      venue.longitude <= 180 &&
      !(venue.latitude == 0 && venue.longitude == 0);

  // ==========================================================
  // AUTO SCROLL TO CONTACT INFORMATION
  // ==========================================================

  Future<void> _viewContactInformation() async {
    FocusScope.of(context).unfocus();

    final targetContext =
        _contactSectionKey.currentContext;

    if (targetContext == null) return;

    await Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOutCubic,
      alignment: 0.05,
    );
  }

  // ==========================================================
  // OPEN EXISTING MAP AND SELECT THIS VENUE
  // ==========================================================

  void _viewInMap() {
    if (!_hasCoordinates) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Map location is unavailable for this venue.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    HomeScreen.openMap(
      context,
      venueId: venue.id,
    );
  }

  // ==========================================================
  // COPY CONTACT INFORMATION
  // ==========================================================

  Future<void> _copyToClipboard(
    BuildContext context,
    String text,
    String label,
  ) async {
    try {
      await Clipboard.setData(
        ClipboardData(text: text),
      );

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$label copied to clipboard'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to copy. Please try again.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ==========================================================
  // VENUE TYPE ICONS
  // ==========================================================

  IconData _iconForVenueType(String type) {
    final lower = type.toLowerCase();

    if (lower.contains('pool') ||
        lower.contains('water') ||
        lower.contains('resort')) {
      return Icons.pool_outlined;
    }

    if (lower.contains('garden') ||
        lower.contains('lawn')) {
      return Icons.park_outlined;
    }

    if (lower.contains('hotel') ||
        lower.contains('room')) {
      return Icons.hotel_outlined;
    }

    if (lower.contains('hall') ||
        lower.contains('convention')) {
      return Icons.meeting_room_outlined;
    }

    if (lower.contains('beach')) {
      return Icons.beach_access_outlined;
    }

    return Icons.celebration_outlined;
  }

  String _formatType(String type) {
    return type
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

  // ==========================================================
  // MAIN RESPONSIVE VENUE DETAIL SCREEN
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,

      appBar: AppBar(
        backgroundColor: AppTheme.primaryDark,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,

        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: AppTheme.primaryGradient,
          ),
        ),

        leading: IconButton(
          tooltip: 'Back',

          icon: const Icon(
            Icons.arrow_back_rounded,
            color: Colors.white,
          ),

          onPressed: () {
            Navigator.of(context).pop();
          },
        ),

        titleSpacing: 0,

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,

          children: [
            const Text(
              'VENUE PROFILE',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.3,
                color: Color(0xFFB5D8CC),
              ),
            ),

            const SizedBox(height: 4),

            Text(
              venue.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,

              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),

      body: SafeArea(
        top: false,

        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide =
                constraints.maxWidth >= 1000;

            return SingleChildScrollView(
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,

              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 28 : 14,
                vertical: isWide ? 26 : 16,
              ),

              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 1400,
                  ),

                  child: SizedBox(
                    width: double.infinity,

                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.stretch,

                      children: [
                        _buildHeroBanner(context),

                        const SizedBox(height: 20),

                        _buildResponsiveContent(context),

                        const SizedBox(height: 12),

                        const Text(
                          'Discover local. Celebrate better.',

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
              ),
            );
          },
        ),
      ),
    );
  }

  // ==========================================================
  // RESPONSIVE VENUE INFORMATION AND REVIEWS
  // ==========================================================

  Widget _buildResponsiveContent(
    BuildContext context,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final isWide = width >= 950;

        const gap = 20.0;

        final detailsWidth = isWide
            ? (width - gap) * 0.55
            : width;

        final reviewsWidth = isWide
            ? width - gap - detailsWidth
            : width;

        return Wrap(
          spacing: gap,
          runSpacing: gap,

          children: [
            SizedBox(
              key: const ValueKey('venue_information'),
              width: detailsWidth,

              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,

                children: [
                  _buildKeySpecsCard(),

                  const SizedBox(height: 16),

                  _buildAboutCard(),

                  const SizedBox(height: 16),

                  // Target of automatic scrolling.
                  KeyedSubtree(
                    key: _contactSectionKey,

                    child:
                        _buildLocationCoordinatesCard(
                      context,
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(
              key: const ValueKey('venue_reviews'),
              width: reviewsWidth,
              child: _buildReviewsContainer(),
            ),
          ],
        );
      },
    );
  }

  // ==========================================================
  // PREMIUM EMERALD HERO BANNER
  // ==========================================================

  Widget _buildHeroBanner(BuildContext context) {
    final resolvedUrl =
        LocalDataService.resolveImageUrl(
      venue.imageUrl,
    );

    return Container(
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: AppTheme.largeRadius,
        boxShadow: AppTheme.floatingShadow,
      ),

      clipBehavior: Clip.antiAlias,

      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;

          final isWide = width >= 850;

          final photoWidth =
              isWide ? width * 0.50 : width;

          final infoWidth =
              isWide ? width - photoWidth : width;

          return Wrap(
            crossAxisAlignment:
                WrapCrossAlignment.center,

            children: [
              SizedBox(
                width: photoWidth,

                child: _buildVenuePhoto(
                  context,
                  resolvedUrl,
                ),
              ),

              SizedBox(
                width: infoWidth,

                child: _buildHeroInformation(
                  context,
                  isWide,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ==========================================================
  // VENUE HERO INFORMATION
  // ==========================================================

  Widget _buildHeroInformation(
    BuildContext context,
    bool isWide,
  ) {
    return Padding(
      padding: EdgeInsets.all(
        isWide ? 30 : 20,
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        mainAxisSize: MainAxisSize.min,

        children: [
          const Text(
            'DISCOVER LOCAL EVENT SPACES',

            style: TextStyle(
              color: AppTheme.gold,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.3,
            ),
          ),

          const SizedBox(height: 14),

          // DIRECTORY LISTING STATUS
          // Does not imply official accreditation.

          _buildHeroChip(
            icon: venue.isActive
                ? Icons.location_on_outlined
                : Icons.pause_circle_outline,

            label: _status,

            background: venue.isActive
                ? AppTheme.primaryLight
                : AppTheme.dangerLight,

            foreground: venue.isActive
                ? AppTheme.primaryDark
                : AppTheme.danger,
          ),

          const SizedBox(height: 14),

          Text(
            venue.name,

            style: TextStyle(
              color: Colors.white,
              fontSize: isWide ? 34 : 25,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              height: 1.2,
            ),
          ),

          const SizedBox(height: 12),

          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              const Icon(
                Icons.location_on_outlined,
                color: AppTheme.gold,
                size: 19,
              ),

              const SizedBox(width: 6),

              Expanded(
                child: Text(
                  _location,

                  style: const TextStyle(
                    color: Color(0xFFD4EAE4),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ORIGINAL VENUE TYPES AND CAPACITY

          Wrap(
            spacing: 8,
            runSpacing: 8,

            children: [
              if (venue.venueTypes.isEmpty)
                _buildHeroChip(
                  icon: Icons.celebration_outlined,
                  label: 'Event Venue',

                  background:
                      Colors.white.withValues(
                    alpha: 0.10,
                  ),

                  foreground: Colors.white,
                ),

              for (final type in venue.venueTypes)
                _buildHeroChip(
                  icon: _iconForVenueType(type),

                  label: _formatType(type),

                  background:
                      Colors.white.withValues(
                    alpha: 0.10,
                  ),

                  foreground: Colors.white,
                ),

              _buildHeroChip(
                icon: Icons.groups_outlined,

                label: '${venue.capacity} pax',

                background:
                    Colors.white.withValues(
                  alpha: 0.10,
                ),

                foreground: Colors.white,
              ),
            ],
          ),

          const SizedBox(height: 22),

          _buildContactActions(),
        ],
      ),
    );
  }

  // ==========================================================
  // REUSABLE HERO CHIP
  // ==========================================================

  Widget _buildHeroChip({
    required IconData icon,
    required String label,
    required Color background,
    required Color foreground,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),

      decoration: BoxDecoration(
        color: background,
        borderRadius: AppTheme.pillRadius,
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(
            icon,
            size: 15,
            color: foreground,
          ),

          const SizedBox(width: 5),

          Flexible(
            child: Text(
              label,

              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // ESTIMATED RENTAL AND NEW CONTACT ACTIONS
  //
  // No booking or payment transaction.
  // ==========================================================

  Widget _buildContactActions() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: Colors.white.withValues(
          alpha: 0.08,
        ),

        borderRadius: AppTheme.mediumRadius,

        border: Border.all(
          color: Colors.white.withValues(
            alpha: 0.15,
          ),
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,

        children: [
          const Text(
            'ESTIMATED RENTAL',

            style: TextStyle(
              color: AppTheme.gold,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            _price,

            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            _phone.isNotEmpty
                ? 'Contact the venue directly to confirm '
                    'rates, inclusions and availability.'
                : 'Contact number is currently unavailable. '
                    'View the listed address and map location.',

            style: const TextStyle(
              color: Color(0xFFB5D8CC),
              fontSize: 11.5,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 14),

          // ==================================================
          // NEW: VIEW CONTACT INFORMATION
          // Automatic smooth scrolling.
          // ==================================================

          ElevatedButton.icon(
            onPressed: _viewContactInformation,

            icon: const Icon(
              Icons.contact_phone_outlined,
              size: 19,
            ),

            label: const Text(
              'View Contact Information',

              textAlign: TextAlign.center,

              style: TextStyle(
                fontWeight: FontWeight.w800,
              ),
            ),

            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryLight,
              foregroundColor: AppTheme.primaryDark,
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
          ),

          const SizedBox(height: 10),

          // ==================================================
          // NEW: VIEW SELECTED VENUE IN EXISTING MAP
          // ==================================================

          OutlinedButton.icon(
            onPressed: _hasCoordinates
                ? _viewInMap
                : null,

            icon: const Icon(
              Icons.map_outlined,
              size: 19,
            ),

            label: const Text(
              'View in Map',

              style: TextStyle(
                fontWeight: FontWeight.w800,
              ),
            ),

            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,

              disabledForegroundColor:
                  Colors.white38,

              minimumSize: const Size(0, 46),

              side: BorderSide(
                color: Colors.white.withValues(
                  alpha: 0.35,
                ),
              ),

              backgroundColor:
                  Colors.white.withValues(
                alpha: 0.06,
              ),

              shape: const RoundedRectangleBorder(
                borderRadius: AppTheme.mediumRadius,
              ),
            ),
          ),

          const SizedBox(height: 8),

          const Row(
            mainAxisAlignment:
                MainAxisAlignment.center,

            children: [
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: Color(0xFFB5D8CC),
              ),

              SizedBox(width: 4),

              Flexible(
                child: Text(
                  'Contact details are available below',

                  textAlign: TextAlign.center,

                  style: TextStyle(
                    color: Color(0xFFB5D8CC),
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // PHOTO FALLBACK
  // ==========================================================

  Widget _buildPhotoFallback() {
    return ColoredBox(
      color: AppTheme.surfaceContainer,

      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Container(
              padding: const EdgeInsets.all(18),

              decoration: const BoxDecoration(
                color: AppTheme.primaryLight,
                shape: BoxShape.circle,
              ),

              child: const Icon(
                Icons.villa_outlined,
                color: AppTheme.primary,
                size: 42,
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              'No photo available',

              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // ORIGINAL VENUE PHOTO
  // ==========================================================

  Widget _buildVenuePhoto(
    BuildContext context,
    String? imageUrl,
  ) {
    if (imageUrl == null ||
        imageUrl.trim().isEmpty) {
      return AspectRatio(
        aspectRatio: 3 / 2,
        child: _buildPhotoFallback(),
      );
    }

    return AspectRatio(
      aspectRatio: 3 / 2,

      child: Image.network(
        imageUrl,

        width: double.infinity,
        height: double.infinity,

        fit: BoxFit.cover,

        alignment: Alignment.center,

        filterQuality: FilterQuality.medium,

        frameBuilder: (
          context,
          child,
          frame,
          wasSynchronouslyLoaded,
        ) {
          if (frame == null &&
              !wasSynchronouslyLoaded) {
            return const ColoredBox(
              color: AppTheme.surfaceContainer,

              child: Center(
                child: CircularProgressIndicator(
                  color: AppTheme.primary,
                ),
              ),
            );
          }

          return Stack(
            fit: StackFit.expand,

            children: [
              child,

              Positioned(
                bottom: 0,
                left: 0,
                right: 0,

                child: IgnorePointer(
                  child: Container(
                    height: 80,

                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,

                        colors: [
                          Colors.transparent,
                          Color(0x99000000),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              Positioned(
                top: 12,
                right: 12,

                child: Material(
                  color: const Color(0xC9033B35),
                  borderRadius: AppTheme.smallRadius,

                  child: IconButton(
                    tooltip: 'View full photo',

                    onPressed: () {
                      _openFullPhoto(
                        context,
                        imageUrl,
                      );
                    },

                    icon: const Icon(
                      Icons.fullscreen_rounded,
                      color: Colors.white,
                      size: 25,
                    ),

                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                  ),
                ),
              ),

              const Positioned(
                left: 14,
                bottom: 14,

                child: Row(
                  children: [
                    Icon(
                      Icons.image_outlined,
                      size: 17,
                      color: Colors.white,
                    ),

                    SizedBox(width: 6),

                    Text(
                      'Venue photo',

                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },

        errorBuilder: (_, _, _) =>
            _buildPhotoFallback(),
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
        final screenSize =
            MediaQuery.sizeOf(dialogContext);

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
                  padding: const EdgeInsets.fromLTRB(
                    16, 10, 8, 10,
                  ),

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
                          crossAxisAlignment:
                              CrossAxisAlignment.start,

                          children: [
                            Text(
                              venue.name,

                              maxLines: 2,

                              overflow:
                                  TextOverflow.ellipsis,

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
                          Navigator.of(
                            dialogContext,
                          ).pop();
                        },

                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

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

                          loadingBuilder: (
                            context,
                            child,
                            progress,
                          ) {
                            if (progress == null) {
                              return child;
                            }

                            return const Center(
                              child:
                                  CircularProgressIndicator(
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
                    mainAxisAlignment:
                        MainAxisAlignment.center,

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
  // REUSABLE PREMIUM SECTION CARD
  // ==========================================================

  Widget _buildSectionCard({
    required IconData icon,
    required String title,
    String? subtitle,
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
                  size: 21,
                  color: AppTheme.primary,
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

                    if (subtitle != null) ...[
                      const SizedBox(height: 4),

                      Text(
                        subtitle,

                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 11.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          const Divider(
            height: 1,
            color: AppTheme.borderLight,
          ),

          const SizedBox(height: 16),

          child,
        ],
      ),
    );
  }

  // ==========================================================
  // VENUE OVERVIEW
  // ==========================================================

  Widget _buildKeySpecsCard() {
    return _buildSectionCard(
      icon: Icons.dashboard_outlined,

      title: 'Venue Overview',

      subtitle: 'Essential venue information',

      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;

          const spacing = 10.0;

          final columns = width >= 520
              ? 3
              : width >= 280
                  ? 2
                  : 1;

          final itemWidth =
              (width - spacing * (columns - 1)) /
                  columns;

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,

            children: [
              SizedBox(
                width: itemWidth,

                child: _buildSpecItem(
                  icon: Icons.groups_outlined,
                  label: 'Max Guest Capacity',
                  value: '${venue.capacity} pax',
                  accent: AppTheme.primary,
                ),
              ),

              SizedBox(
                width: itemWidth,

                child: _buildSpecItem(
                  icon: venue.isActive
                      ? Icons.location_on_outlined
                      : Icons.pause_circle_outline,

                  label: 'Listing Status',

                  value: _status,

                  accent: venue.isActive
                      ? AppTheme.primary
                      : AppTheme.danger,
                ),
              ),

              SizedBox(
                width: itemWidth,

                child: _buildSpecItem(
                  icon: Icons.payments_outlined,
                  label: 'Estimated Rental',
                  value: _price,

                  accent: const Color(0xFF956023),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ==========================================================
  // PREMIUM SPECIFICATION ITEM
  // ==========================================================

  Widget _buildSpecItem({
    required IconData icon,
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      constraints: const BoxConstraints(
        minHeight: 108,
      ),

      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,

        borderRadius: AppTheme.mediumRadius,

        border: Border.all(
          color: AppTheme.borderLight,
        ),
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Icon(
            icon,
            color: accent,
            size: 23,
          ),

          const SizedBox(height: 10),

          Text(
            label,

            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            value,

            style: TextStyle(
              color: accent,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // ABOUT THIS VENUE
  // ==========================================================

  Widget _buildAboutCard() {
    final description =
        (venue.description ?? '').trim();

    return _buildSectionCard(
      icon: Icons.villa_outlined,

      title: 'About this Venue',

      subtitle: 'Learn more about this event space',

      child: Text(
        description.isNotEmpty
            ? description
            : 'This event venue is located in '
                '$_location, with a listed guest capacity '
                'of ${venue.capacity} pax. '
                'Contact the venue directly for more '
                'information about its facilities, '
                'services and rental inclusions.',

        style: const TextStyle(
          color: AppTheme.textBody,
          fontSize: 14,
          height: 1.7,
        ),
      ),
    );
  }

  // ==========================================================
  // LOCATION AND CONTACT INFORMATION
  // AUTOMATIC SCROLL DESTINATION
  // ==========================================================

  Widget _buildLocationCoordinatesCard(
    BuildContext context,
  ) {
    return _buildSectionCard(
      icon: Icons.contact_phone_outlined,

      title: 'Location & Contact Information',

      subtitle: 'Connect directly with the venue',

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,

        children: [
          // COMPLETE ADDRESS

          _buildDetailRow(
            icon: Icons.location_on_outlined,

            title: 'Complete Address',

            subtitle: _address,

            onCopy: () {
              _copyToClipboard(
                context,
                _address,
                'Venue address',
              );
            },
          ),

          const Divider(
            height: 26,
            color: AppTheme.borderLight,
          ),

          // GPS COORDINATES

          _buildDetailRow(
            icon: Icons.map_outlined,

            title: 'GPS Coordinates',

            subtitle: _hasCoordinates
                ? '${venue.latitude.toStringAsFixed(5)}, '
                    '${venue.longitude.toStringAsFixed(5)}'
                : 'Location coordinates unavailable',

            onCopy: _hasCoordinates
                ? () {
                    _copyToClipboard(
                      context,
                      '${venue.latitude}, ${venue.longitude}',
                      'GPS coordinates',
                    );
                  }
                : null,
          ),

          const Divider(
            height: 26,
            color: AppTheme.borderLight,
          ),

          // CONTACT NUMBER

          _buildDetailRow(
            icon: Icons.phone_outlined,

            title: 'Contact Number',

            subtitle: _phone.isNotEmpty
                ? _phone
                : 'No contact number listed',

            onCopy: _phone.isNotEmpty
                ? () {
                    _copyToClipboard(
                      context,
                      _phone,
                      'Contact number',
                    );
                  }
                : null,
          ),

          const Divider(
            height: 26,
            color: AppTheme.borderLight,
          ),

          // RENTAL INFORMATION

          _buildDetailRow(
            icon: Icons.payments_outlined,

            title: 'Estimated Rental',

            subtitle: _price,
          ),

          const SizedBox(height: 18),

          // ADDITIONAL MAP SHORTCUT

          OutlinedButton.icon(
            onPressed: _hasCoordinates
                ? _viewInMap
                : null,

            icon: const Icon(
              Icons.map_outlined,
              size: 20,
            ),

            label: const Text(
              'View in Map',

              style: TextStyle(
                fontWeight: FontWeight.w700,
              ),
            ),

            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.primary,

              minimumSize: const Size(0, 46),

              side: const BorderSide(
                color: AppTheme.primary,
              ),

              shape: const RoundedRectangleBorder(
                borderRadius: AppTheme.mediumRadius,
              ),
            ),
          ),

          if (_phone.isEmpty) ...[
            const SizedBox(height: 14),

            Container(
              padding: const EdgeInsets.all(12),

              decoration: const BoxDecoration(
                color: AppTheme.surfaceContainerLow,
                borderRadius: AppTheme.smallRadius,
              ),

              child: const Text(
                'This venue has not provided a contact '
                'number in the directory.',

                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 11.5,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================================
  // RESPONSIVE CONTACT DETAIL ROW
  // ==========================================================

  Widget _buildDetailRow({
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onCopy,
  }) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,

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
            size: 20,
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Text(
                title,

                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 5),

              SelectableText(
                subtitle,

                style: const TextStyle(
                  color: AppTheme.textDark,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),

        if (onCopy != null) ...[
          const SizedBox(width: 6),

          IconButton(
            tooltip: 'Copy $title',

            onPressed: onCopy,

            icon: const Icon(
              Icons.copy_rounded,
              color: AppTheme.primary,
              size: 19,
            ),

            style: IconButton.styleFrom(
              backgroundColor: AppTheme.primaryLight,
            ),
          ),
        ],
      ],
    );
  }

  // ==========================================================
  // CUSTOMER REVIEWS AND AI SENTIMENT ANALYSIS
  //
  // Customer-only review submission is handled
  // by the updated ReviewsSection and ReviewService.
  // ==========================================================

  Widget _buildReviewsContainer() {
    return _buildSectionCard(
      icon: Icons.rate_review_outlined,

      title: 'Customer Reviews & Sentiment',

      subtitle: 'Discover customer experiences',

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,

        children: [
          Container(
            padding: const EdgeInsets.all(12),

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
                Container(
                  width: 36,
                  height: 36,

                  decoration: const BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: AppTheme.smallRadius,
                  ),

                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: AppTheme.primary,
                    size: 20,
                  ),
                ),

                const SizedBox(width: 10),

                const Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Text(
                        'AI-Powered Sentiment Analysis',

                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primary,
                        ),
                      ),

                      SizedBox(height: 5),

                      Text(
                        'Customer feedback is analyzed '
                        'and classified as positive, '
                        'neutral, or negative.',

                        style: TextStyle(
                          fontSize: 11,
                          height: 1.5,
                          color: AppTheme.textBody,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Existing venue reviews integration.

          ReviewsSection(
            entityType: 'venue',
            entityId: venue.id,
          ),
        ],
      ),
    );
  }
}