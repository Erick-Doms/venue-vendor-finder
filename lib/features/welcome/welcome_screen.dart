import 'package:flutter/material.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/features/auth/login_screen.dart';
import 'package:venue_vendor_finder/features/auth/register_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  // ==========================================================
  // NAVIGATION
  // ==========================================================

  void _openLogin(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const LoginScreen(),
      ),
    );
  }

  void _openRegister(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const RegisterScreen(),
      ),
    );
  }

  // ==========================================================
  // MAIN RESPONSIVE LAYOUT
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;

            return SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 1440,
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isWide ? 48 : 16,
                    ),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.stretch,
                      children: [
                        _buildHeader(context, isWide),

                        SizedBox(
                          height: isWide ? 20 : 8,
                        ),

                        _buildHero(context, isWide),

                        SizedBox(
                          height: isWide ? 64 : 36,
                        ),

                        _buildFeatures(isWide),

                        SizedBox(
                          height: isWide ? 56 : 28,
                        ),

                        _buildBusinessBanner(
                          context,
                          isWide,
                        ),

                        const SizedBox(height: 32),

                        _buildFooter(),

                        const SizedBox(height: 24),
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
  // HEADER AND BRANDING
  // ==========================================================

  Widget _buildHeader(
    BuildContext context,
    bool isWide,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: isWide ? 24 : 16,
      ),
      child: Row(
        children: [
          Container(
            width: isWide ? 52 : 44,
            height: isWide ? 52 : 44,
            decoration: BoxDecoration(
              color: AppTheme.primary,
              borderRadius:
                  BorderRadius.circular(14),
              boxShadow: AppTheme.softShadow,
            ),
            child: ClipRRect(
              borderRadius:
                  BorderRadius.circular(14),
              child: Image.asset(
                'assets/logo.jpeg',
                fit: BoxFit.cover,
                errorBuilder: (_, error, stack) {
                  return const Icon(
                    Icons.location_on_rounded,
                    color: Colors.white,
                    size: 28,
                  );
                },
              ),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Venue Vendor Finder',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isWide ? 20 : 14,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textDark,
                    letterSpacing: -0.4,
                  ),
                ),

                const SizedBox(height: 3),

                const Text(
                  'CARAGA REGION',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          TextButton(
            onPressed: () => _openLogin(context),
            child: const Text('Sign in'),
          ),

          if (isWide) ...[
            const SizedBox(width: 12),

            FilledButton(
              onPressed: () =>
                  _openRegister(context),
              child: const Text('Get Started'),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================================
  // PREMIUM HERO SECTION
  // ==========================================================

  Widget _buildHero(
    BuildContext context,
    bool isWide,
  ) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: BorderRadius.circular(
          isWide ? 36 : 28,
        ),
        boxShadow: AppTheme.floatingShadow,
      ),
      child: Stack(
        children: [
          Positioned(
            top: -110,
            right: -100,
            child: _decorativeCircle(360),
          ),

          Positioned(
            bottom: -160,
            left: -100,
            child: _decorativeCircle(320),
          ),

          Padding(
            padding: EdgeInsets.all(
              isWide ? 52 : 24,
            ),
            child: isWide
                ? Row(
                    children: [
                      Expanded(
                        flex: 6,
                        child: _buildHeroContent(
                          context,
                          true,
                        ),
                      ),

                      const SizedBox(width: 40),

                      Expanded(
                        flex: 5,
                        child: _buildIllustration(
                          true,
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      _buildIllustration(false),

                      const SizedBox(height: 24),

                      _buildHeroContent(
                        context,
                        false,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _decorativeCircle(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(
          alpha: 0.035,
        ),
        border: Border.all(
          color: Colors.white.withValues(
            alpha: 0.07,
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // HERO TEXT AND ACTION BUTTONS
  // ==========================================================

  Widget _buildHeroContent(
    BuildContext context,
    bool isWide,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: Colors.white.withValues(
              alpha: 0.1,
            ),
            borderRadius: AppTheme.pillRadius,
            border: Border.all(
              color: Colors.white.withValues(
                alpha: 0.15,
              ),
            ),
          ),
          child: const Text(
            'DISCOVER LOCAL. CELEBRATE BETTER.',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFFF1D3A6),
              letterSpacing: 0.8,
            ),
          ),
        ),

        const SizedBox(height: 22),

        Text(
          'Your perfect event\nstarts here.',
          style: TextStyle(
            fontSize: isWide ? 56 : 34,
            fontWeight: FontWeight.w800,
            height: 1.12,
            letterSpacing: isWide ? -2.2 : -1.2,
            color: Colors.white,
          ),
        ),

        const SizedBox(height: 18),

        Text(
          'Discover beautiful venues, local event '
          'vendors, and meaningful customer '
          'insights across Caraga Region.',
          style: TextStyle(
            fontSize: isWide ? 17 : 14,
            height: 1.65,
            color: const Color(0xFFD4EAE4),
          ),
        ),

        const SizedBox(height: 28),

        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _heroTag(
              Icons.location_on_outlined,
              'Caraga Region',
            ),
            _heroTag(
              Icons.auto_awesome_rounded,
              'AI Insights',
            ),
            _heroTag(
              Icons.storefront_outlined,
              'Local Businesses',
            ),
          ],
        ),

        const SizedBox(height: 28),

        if (isWide)
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _primaryAction(context),
              _secondaryAction(context),
            ],
          )
        else
          Column(
            crossAxisAlignment:
                CrossAxisAlignment.stretch,
            children: [
              _primaryAction(context),

              const SizedBox(height: 12),

              _secondaryAction(context),
            ],
          ),

        const SizedBox(height: 18),

        const Text(
          'Connect with local businesses. '
          'Plan with confidence.',
          style: TextStyle(
            color: Color(0xFFB8D8D0),
            fontSize: 12,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _heroTag(
    IconData icon,
    String label,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 15,
          color: AppTheme.gold,
        ),

        const SizedBox(width: 5),

        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _primaryAction(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () => _openLogin(context),

      icon: const Icon(
        Icons.explore_outlined,
        size: 20,
      ),

      label: const Text('Get Started'),

      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primary,
        elevation: 0,
        minimumSize: const Size(0, 54),
        padding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 16,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: AppTheme.mediumRadius,
        ),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _secondaryAction(BuildContext context) {
    return OutlinedButton(
      onPressed: () => _openRegister(context),

      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 54),
        side: const BorderSide(
          color: Color(0xFF83B7AB),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 16,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: AppTheme.mediumRadius,
        ),
      ),

      child: const Text('Create an account'),
    );
  }

  // ==========================================================
  // LIGHTWEIGHT HERO ILLUSTRATION
  // ==========================================================

  Widget _buildIllustration(bool isWide) {
    return SizedBox(
      height: isWide ? 380 : 220,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;

          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: height * 0.90,
                height: height * 0.90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(
                      alpha: 0.15,
                    ),
                  ),
                ),
              ),

              Container(
                width: height * 0.67,
                height: height * 0.67,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(
                      alpha: 0.18,
                    ),
                  ),
                ),
              ),

              // Main venue discovery card.
              Transform.rotate(
                angle: -0.05,
                child: Container(
                  width: width * 0.74,
                  padding: EdgeInsets.all(
                    isWide ? 20 : 14,
                  ),
                  decoration: AppTheme.premiumCard(
                    radius: 24,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        height: isWide ? 150 : 76,
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          gradient:
                              AppTheme.softGradient,
                          borderRadius:
                              AppTheme.mediumRadius,
                        ),
                        child: Icon(
                          Icons.villa_outlined,
                          color: AppTheme.primary,
                          size: isWide ? 96 : 52,
                        ),
                      ),

                      const SizedBox(height: 14),

                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Discover Caraga',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textDark,
                          ),
                        ),
                      ),

                      const SizedBox(height: 4),

                      const Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            color: AppTheme.primary,
                            size: 14,
                          ),

                          SizedBox(width: 4),

                          Expanded(
                            child: Text(
                              'Venues and local vendors',
                              maxLines: 1,
                              overflow:
                                  TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              Positioned(
                top: 6,
                right: 4,
                child: _floatingIcon(
                  Icons.location_on_rounded,
                  AppTheme.gold,
                  AppTheme.primaryDark,
                  isWide,
                ),
              ),

              Positioned(
                top: height * 0.28,
                left: 0,
                child: _floatingIcon(
                  Icons.storefront_rounded,
                  AppTheme.primaryLight,
                  AppTheme.primary,
                  isWide,
                ),
              ),

              Positioned(
                bottom: 4,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: AppTheme.premiumCard(
                    radius: 16,
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        color: AppTheme.accent,
                        size: 19,
                      ),

                      SizedBox(width: 8),

                      Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AI Sentiment',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textDark,
                            ),
                          ),

                          Text(
                            'Customer insights',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _floatingIcon(
    IconData icon,
    Color background,
    Color foreground,
    bool isWide,
  ) {
    return Container(
      width: isWide ? 64 : 44,
      height: isWide ? 64 : 44,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(
          isWide ? 20 : 14,
        ),
        boxShadow: AppTheme.floatingShadow,
      ),
      child: Icon(
        icon,
        color: foreground,
        size: isWide ? 32 : 23,
      ),
    );
  }

  // ==========================================================
  // SYSTEM FEATURES SECTION
  // ==========================================================

  Widget _buildFeatures(bool isWide) {
    const features = [
      _WelcomeFeature(
        icon: Icons.villa_outlined,
        title: 'Discover Venues',
        description:
            'Explore resorts, halls and spaces '
            'for your special occasions.',
        color: AppTheme.primary,
      ),

      _WelcomeFeature(
        icon: Icons.storefront_outlined,
        title: 'Local Vendors',
        description:
            'Find local event services and '
            'small businesses.',
        color: Color(0xFF9A5B24),
      ),

      _WelcomeFeature(
        icon: Icons.map_outlined,
        title: 'Explore the Map',
        description:
            'Locate venues and vendors '
            'through an interactive map.',
        color: Color(0xFF2563EB),
      ),

      _WelcomeFeature(
        icon: Icons.auto_awesome_rounded,
        title: 'AI Sentiment',
        description:
            'Understand positive, neutral '
            'and negative review sentiments.',
        color: Color(0xFF7C3AED),
      ),

      _WelcomeFeature(
        icon: Icons.rate_review_outlined,
        title: 'Customer Reviews',
        description:
            'Read and share experiences '
            'to support informed decisions.',
        color: Color(0xFFB7791F),
      ),

      _WelcomeFeature(
        icon: Icons.add_business_outlined,
        title: 'List Your Business',
        description:
            'Submit your business or venue '
            'for administrator approval.',
        color: AppTheme.success,
      ),
    ];

    return Column(
      children: [
        const Text(
          'EXPLORE THE POSSIBILITIES',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: AppTheme.accent,
            letterSpacing: 1.5,
          ),
        ),

        const SizedBox(height: 12),

        Text(
          'Everything for your event.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: isWide ? 38 : 26,
            fontWeight: FontWeight.w800,
            color: AppTheme.textDark,
            letterSpacing: -1,
          ),
        ),

        const SizedBox(height: 10),

        const Text(
          'One platform to discover places, connect '
          'with businesses and plan meaningful events.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.textMuted,
            fontSize: 14,
            height: 1.6,
          ),
        ),

        const SizedBox(height: 28),

        LayoutBuilder(
          builder: (context, constraints) {
            final columns =
                constraints.maxWidth >= 1000
                    ? 3
                    : constraints.maxWidth >= 300
                        ? 2
                        : 1;

            final spacing = isWide ? 20.0 : 12.0;

            final itemWidth =
                (constraints.maxWidth -
                        spacing * (columns - 1)) /
                    columns;

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: features.map((feature) {
                return SizedBox(
                  width: itemWidth,
                  child: _buildFeatureCard(
                    feature,
                    isWide,
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildFeatureCard(
    _WelcomeFeature feature,
    bool isWide,
  ) {
    return Container(
      padding: EdgeInsets.all(
        isWide ? 24 : 14,
      ),
      constraints: BoxConstraints(
        minHeight: isWide ? 190 : 180,
      ),
      decoration: AppTheme.premiumCard(
        radius: 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: isWide ? 56 : 44,
            height: isWide ? 56 : 44,
            decoration: BoxDecoration(
              color: feature.color.withValues(
                alpha: 0.09,
              ),
              borderRadius:
                  BorderRadius.circular(14),
            ),
            child: Icon(
              feature.icon,
              color: feature.color,
              size: isWide ? 27 : 23,
            ),
          ),

          const SizedBox(height: 16),

          Text(
            feature.title,
            style: TextStyle(
              fontSize: isWide ? 17 : 14,
              fontWeight: FontWeight.w800,
              color: AppTheme.textDark,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            feature.description,
            style: TextStyle(
              fontSize: isWide ? 13.5 : 12,
              height: 1.5,
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // BUSINESS OWNER CALL TO ACTION
  // ==========================================================

  Widget _buildBusinessBanner(
    BuildContext context,
    bool isWide,
  ) {
    return Container(
      padding: EdgeInsets.all(
        isWide ? 36 : 24,
      ),
      decoration: BoxDecoration(
        gradient: AppTheme.softGradient,
        borderRadius:
            AppTheme.extraLargeRadius,
        border: Border.all(
          color: AppTheme.border,
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius:
                  AppTheme.mediumRadius,
            ),
            child: const Icon(
              Icons.add_business_rounded,
              size: 30,
              color: AppTheme.primary,
            ),
          ),

          const SizedBox(height: 18),

          Text(
            'Grow your local business.',
            style: TextStyle(
              fontSize: isWide ? 32 : 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: AppTheme.textDark,
            ),
          ),

          const SizedBox(height: 12),

          const Text(
            'Own a catering service, cake shop, '
            'photography business, resort or event '
            'space? Submit your business or venue '
            'to our directory and become more '
            'discoverable to potential customers '
            'after administrator approval.',
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.textBody,
              height: 1.65,
            ),
          ),

          const SizedBox(height: 22),

          FilledButton.icon(
            onPressed: () => _openLogin(context),
            icon: const Icon(
              Icons.arrow_forward_rounded,
              size: 19,
            ),
            label: const Text('List Your Business'),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // FOOTER
  // ==========================================================

  Widget _buildFooter() {
    return const Column(
      children: [
        Divider(),

        SizedBox(height: 24),

        Icon(
          Icons.location_on_outlined,
          color: AppTheme.primary,
          size: 26,
        ),

        SizedBox(height: 10),

        Text(
          'Venue Vendor Finder',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.textDark,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),

        SizedBox(height: 8),

        Text(
          'Connecting local businesses and '
          'communities across Caraga.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.textMuted,
            fontSize: 12,
            height: 1.5,
          ),
        ),

        SizedBox(height: 14),

        Text(
          'Discover. Connect. Celebrate.',
          style: TextStyle(
            color: AppTheme.accent,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// FEATURE DATA MODEL
// ============================================================

class _WelcomeFeature {
  final IconData icon;
  final String title;
  final String description;
  final Color color;

  const _WelcomeFeature({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
  });
}