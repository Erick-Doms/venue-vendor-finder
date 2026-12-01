import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/models/vendor.dart';
import 'package:venue_vendor_finder/data/services/local_data_service.dart';
import 'package:venue_vendor_finder/features/reviews/reviews_section.dart';

class VendorDetailScreen extends StatelessWidget {
  final Vendor vendor;

  const VendorDetailScreen({
    super.key,
    required this.vendor,
  });

  // ==========================================================
  // CONTACT AND BUSINESS INFORMATION
  // ==========================================================

  String get _phone => (vendor.contactNumber ?? '').trim();

  String get _email => (vendor.contactEmail ?? '').trim();

  String get _location => '${vendor.city}, ${vendor.province}';

  String get _categoryLabel {
    return vendor.category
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

  // Directory inclusion only.
  // Does not imply formal verification or accreditation.
  String get _listingLabel => 'Listed in Caraga';

  // ==========================================================
  // COPY CONTACT INFORMATION
  // ==========================================================

  Future<void> _copyToClipboard(
    BuildContext context,
    String text,
    String label,
  ) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));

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
          content: Text('Unable to copy. Please try again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ==========================================================
  // DIRECT BUSINESS INQUIRY
  // NO BOOKING OR PAYMENT SYSTEM
  // ==========================================================

  void _inquireNow(BuildContext context) {
    if (_phone.isNotEmpty) {
      _copyToClipboard(
        context,
        _phone,
        'Direct contact number',
      );
    } else if (_email.isNotEmpty) {
      _copyToClipboard(
        context,
        _email,
        'Contact email',
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No contact information available for this vendor.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ==========================================================
  // CATEGORY ICONS
  // ==========================================================

  IconData _iconForCategory(String category) {
    final lower = category.toLowerCase();

    if (lower.contains('cake') || lower.contains('pastr')) {
      return Icons.cake_outlined;
    }

    if (lower.contains('food') ||
        lower.contains('beverage') ||
        lower.contains('snack')) {
      return Icons.restaurant_outlined;
    }

    if (lower.contains('eatery') || lower.contains('sisig')) {
      return Icons.ramen_dining_outlined;
    }

    if (lower.contains('pizz')) {
      return Icons.local_pizza_outlined;
    }

    if (lower.contains('cater')) {
      return Icons.room_service_outlined;
    }

    if (lower.contains('photo') || lower.contains('video')) {
      return Icons.photo_camera_outlined;
    }

    if (lower.contains('sound') ||
        lower.contains('light') ||
        lower.contains('dj')) {
      return Icons.speaker_group_outlined;
    }

    if (lower.contains('decor') ||
        lower.contains('flower') ||
        lower.contains('florist')) {
      return Icons.local_florist_outlined;
    }

    return Icons.storefront_outlined;
  }

  // ==========================================================
  // MAIN RESPONSIVE VENDOR DETAIL SCREEN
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
              'VENDOR PROFILE',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.3,
                color: Color(0xFFB5D8CC),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              vendor.businessName,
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
            final isWide = constraints.maxWidth >= 1000;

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
  // RESPONSIVE INFORMATION AND REVIEWS
  // ==========================================================

  Widget _buildResponsiveContent(BuildContext context) {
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
              key: const ValueKey('vendor_information'),
              width: detailsWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildKeySpecsCard(),
                  const SizedBox(height: 16),
                  _buildAboutCard(),
                  const SizedBox(height: 16),
                  _buildLocationCoordinatesCard(context),
                ],
              ),
            ),

            SizedBox(
              key: const ValueKey('vendor_reviews'),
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
    final resolvedUrl = LocalDataService.resolveImageUrl(
      vendor.imageUrl,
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

          final photoWidth = isWide ? width * 0.50 : width;
          final infoWidth = isWide ? width - photoWidth : width;

          return Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: photoWidth,
                child: _buildVendorPhoto(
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
  // BUSINESS HERO INFORMATION
  //
  // "Caraga Verified" replaced with "Listed in Caraga".
  // No official verification claim.
  // ==========================================================

  Widget _buildHeroInformation(
    BuildContext context,
    bool isWide,
  ) {
    return Padding(
      padding: EdgeInsets.all(isWide ? 30 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'DISCOVER LOCAL BUSINESSES',
            style: TextStyle(
              color: AppTheme.gold,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.3,
            ),
          ),

          const SizedBox(height: 14),

          // DIRECTORY LISTING AND CATEGORY
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildHeroChip(
                icon: Icons.location_on_outlined,
                label: _listingLabel,
                background: AppTheme.primaryLight,
                foreground: AppTheme.primaryDark,
              ),

              _buildHeroChip(
                icon: _iconForCategory(vendor.category),
                label: _categoryLabel,
                background: Colors.white.withValues(
                  alpha: 0.10,
                ),
                foreground: Colors.white,
              ),
            ],
          ),

          const SizedBox(height: 16),

          Text(
            vendor.businessName,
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
            crossAxisAlignment: CrossAxisAlignment.start,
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

          const SizedBox(height: 20),

          const Text(
            'Discover services and connect directly '
            'with this local business in Caraga.',
            style: TextStyle(
              color: Color(0xFFD4EAE4),
              fontSize: 13,
              height: 1.6,
            ),
          ),

          const SizedBox(height: 22),

          _buildInquiryBox(context),
        ],
      ),
    );
  }

  // ==========================================================
  // HERO BADGE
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
  // DIRECT BUSINESS INQUIRY
  // ==========================================================

  Widget _buildInquiryBox(BuildContext context) {
    final hasContact =
        _phone.isNotEmpty || _email.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: AppTheme.mediumRadius,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'DIRECT BUSINESS INQUIRY',
            style: TextStyle(
              color: AppTheme.gold,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            hasContact
                ? 'Connect with this vendor'
                : 'Contact information unavailable',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Contact the business directly '
            'for service details and availability.',
            style: TextStyle(
              color: Color(0xFFB5D8CC),
              fontSize: 11.5,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 12),

          ElevatedButton.icon(
            onPressed: () => _inquireNow(context),
            icon: const Icon(
              Icons.chat_bubble_outline_rounded,
              size: 19,
            ),
            label: const Text(
              'Inquire Now',
              style: TextStyle(
                fontWeight: FontWeight.w800,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryLight,
              foregroundColor: AppTheme.primaryDark,
              elevation: 0,
              minimumSize: const Size(0, 46),
              shape: const RoundedRectangleBorder(
                borderRadius: AppTheme.mediumRadius,
              ),
            ),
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
              child: Icon(
                _iconForCategory(vendor.category),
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
  // UNIFORM EDGE-TO-EDGE VENDOR PHOTO
  // ==========================================================

  Widget _buildVendorPhoto(
    BuildContext context,
    String? imageUrl,
  ) {
    if (imageUrl == null || imageUrl.trim().isEmpty) {
      return AspectRatio(
        aspectRatio: 3 / 2,
        child: _buildPhotoFallback(),
      );
    }

    return AspectRatio(
      aspectRatio: 3 / 2,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: AppTheme.surfaceContainer,
            child: Image.network(
              imageUrl,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.medium,
              loadingBuilder: (
                context,
                child,
                progress,
              ) {
                if (progress == null) return child;

                return const Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.primary,
                  ),
                );
              },
              errorBuilder: (_, _, _) => _buildPhotoFallback(),
            ),
          ),

          // PHOTO LABEL GRADIENT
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

          // FULLSCREEN PHOTO BUTTON
          Positioned(
            top: 12,
            right: 12,
            child: Material(
              color: const Color(0xC9033B35),
              borderRadius: AppTheme.smallRadius,
              child: IconButton(
                tooltip: 'View full photo',
                onPressed: () {
                  _openFullPhoto(context, imageUrl);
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
                  'Business photo',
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
      ),
    );
  }

  // ==========================================================
  // FULL ORIGINAL PHOTO VIEWER
  // WEB AND MOBILE ZOOM SUPPORT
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
                // PHOTO VIEWER HEADER
                Container(
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    10,
                    8,
                    10,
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
                              vendor.businessName,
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
                              'Original business photo',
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

                // ORIGINAL UNCROPPED IMAGE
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

                // ZOOM INSTRUCTIONS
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
  // REUSABLE PREMIUM INFORMATION CARD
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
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
                  crossAxisAlignment: CrossAxisAlignment.start,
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
  // BUSINESS OVERVIEW
  //
  // Accreditation replaced with Listing Status.
  // ==========================================================

  Widget _buildKeySpecsCard() {
    return _buildSectionCard(
      icon: Icons.dashboard_outlined,
      title: 'Business Overview',
      subtitle: 'Classification and listing status',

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
              (width - spacing * (columns - 1)) / columns;

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: [
              SizedBox(
                width: itemWidth,
                child: _buildSpecItem(
                  icon: _iconForCategory(vendor.category),
                  label: 'Classification',
                  value: _categoryLabel,
                  accent: AppTheme.primary,
                ),
              ),

              // DIRECTORY LISTING STATUS
              SizedBox(
                width: itemWidth,
                child: _buildSpecItem(
                  icon: Icons.location_on_outlined,
                  label: 'Listing Status',
                  value: _listingLabel,
                  accent: AppTheme.primary,
                ),
              ),

              SizedBox(
                width: itemWidth,
                child: _buildSpecItem(
                  icon: Icons.contact_phone_outlined,
                  label: 'Inquiry Method',
                  value: _phone.isNotEmpty
                      ? 'Direct Contact'
                      : _email.isNotEmpty
                          ? 'Email Inquiry'
                          : 'Not Available',
                  accent: AppTheme.primary,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ==========================================================
  // BUSINESS OVERVIEW ITEM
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
        crossAxisAlignment: CrossAxisAlignment.start,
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
  // ABOUT THIS VENDOR
  // ==========================================================

  Widget _buildAboutCard() {
    final description = (vendor.description ?? '').trim();

    return _buildSectionCard(
      icon: Icons.storefront_outlined,
      title: 'About this Vendor',
      subtitle: 'Learn more about this local business',

      child: Text(
        description.isNotEmpty
            ? description
            : 'This local business is listed in '
                '$_location. Contact the vendor '
                'directly for more information '
                'about available services.',
        style: const TextStyle(
          color: AppTheme.textBody,
          fontSize: 14,
          height: 1.7,
        ),
      ),
    );
  }

  // ==========================================================
  // GPS COORDINATES AND CONTACT INFORMATION
  // ==========================================================

  Widget _buildLocationCoordinatesCard(
    BuildContext context,
  ) {
    return _buildSectionCard(
      icon: Icons.location_on_outlined,
      title: 'Location & Contact',
      subtitle: 'Connect directly with the business',

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildDetailRow(
            icon: Icons.location_on_outlined,
            title: 'Location',
            subtitle: _location,
          ),

          const Divider(
            height: 26,
            color: AppTheme.borderLight,
          ),

          // ORIGINAL GPS COORDINATES
          _buildDetailRow(
            icon: Icons.map_outlined,
            title: 'GPS Coordinates',
            subtitle:
                '${vendor.latitude.toStringAsFixed(5)}, '
                '${vendor.longitude.toStringAsFixed(5)}',
            onCopy: () {
              _copyToClipboard(
                context,
                '${vendor.latitude}, ${vendor.longitude}',
                'GPS coordinates',
              );
            },
          ),

          const Divider(
            height: 26,
            color: AppTheme.borderLight,
          ),

          // ORIGINAL CONTACT NUMBER
          _buildDetailRow(
            icon: Icons.phone_outlined,
            title: 'Contact Number',
            subtitle: _phone.isNotEmpty
                ? _phone
                : 'No contact number available',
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

          if (_email.isNotEmpty) ...[
            const Divider(
              height: 26,
              color: AppTheme.borderLight,
            ),

            _buildDetailRow(
              icon: Icons.email_outlined,
              title: 'Email Address',
              subtitle: _email,
              onCopy: () {
                _copyToClipboard(
                  context,
                  _email,
                  'Email address',
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================================
  // RESPONSIVE CONTACT ROW
  // ==========================================================

  Widget _buildDetailRow({
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onCopy,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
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
            crossAxisAlignment: CrossAxisAlignment.start,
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
  // Existing ReviewsSection retained.
  // Existing vendor ID, review API and AI model retained.
  // ==========================================================

  Widget _buildReviewsContainer() {
    return _buildSectionCard(
      icon: Icons.rate_review_outlined,
      title: 'Customer Reviews & Sentiment',
      subtitle: 'Discover customer experiences',

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
              crossAxisAlignment: CrossAxisAlignment.start,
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
                    crossAxisAlignment: CrossAxisAlignment.start,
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

          // ORIGINAL REVIEW INTEGRATION
          ReviewsSection(
            entityType: 'vendor',
            entityId: vendor.id,
          ),
        ],
      ),
    );
  }
}