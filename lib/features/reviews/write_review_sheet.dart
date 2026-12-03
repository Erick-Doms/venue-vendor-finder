import 'package:flutter/material.dart';

import 'package:venue_vendor_finder/core/theme/app_theme.dart';
import 'package:venue_vendor_finder/data/models/review.dart';
import 'package:venue_vendor_finder/data/services/auth_service.dart';
import 'package:venue_vendor_finder/data/services/review_service.dart';

// ============================================================
// OPEN PREMIUM WRITE REVIEW BOTTOM SHEET
//
// RBAC: Only Customer accounts can open this form.
// ============================================================

Future<Review?> showWriteReviewSheet(
  BuildContext context, {
  required String entityType,
  required String entityId,
}) async {
  if (!AuthService.canWriteReviews) {
    final message = !AuthService.isLoggedIn
        ? 'Please log in with a Customer account.'
        : !AuthService.isProfileVerified
            ? 'Unable to verify your account permissions. '
                'Please refresh your profile.'
            : 'Only Customer accounts can submit ratings and reviews.';

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.danger,
        behavior: SnackBarBehavior.floating,
      ),
    );

    return null;
  }

  return showModalBottomSheet<Review>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,

    // Prevent accidental dismissal.

    isDismissible: false,
    enableDrag: false,

    backgroundColor: Colors.transparent,

    constraints: const BoxConstraints(
      maxWidth: 560,
    ),

    builder: (_) => _WriteReviewSheet(
      entityType: entityType,
      entityId: entityId,
    ),
  );
}

// ============================================================
// SUPPORTED REVIEW LANGUAGES
// ============================================================

const List<String> _languages = [
  'Bisaya',
  'Tagalog',
  'English',
  'Mixed',
];

// ============================================================
// WRITE REVIEW SHEET
// ============================================================

class _WriteReviewSheet extends StatefulWidget {
  final String entityType;
  final String entityId;

  const _WriteReviewSheet({
    required this.entityType,
    required this.entityId,
  });

  @override
  State<_WriteReviewSheet> createState() =>
      _WriteReviewSheetState();
}

class _WriteReviewSheetState
    extends State<_WriteReviewSheet> {
  final _controller = TextEditingController();

  final _reviewService = ReviewService();

  int _rating = 0;

  String _language = 'Bisaya';

  bool _saving = false;

  String? _error;

  late final String? _sessionToken;

  late final String _sessionUrl;

  // ==========================================================
  // INITIALIZATION
  // ==========================================================

  @override
  void initState() {
    super.initState();

    _sessionToken = AuthService.token;

    _sessionUrl = AuthService.baseUrl;
  }

  // ==========================================================
  // CUSTOMER-ONLY PERMISSIONS
  //
  // Verify the current session before allowing interaction.
  // ==========================================================

  bool get _hasPermission =>
      AuthService.canWriteReviews &&
      _sessionToken != null &&
      AuthService.token == _sessionToken &&
      AuthService.baseUrl == _sessionUrl;

  bool get _canSubmit =>
      _hasPermission &&
      !_saving &&
      _rating >= 1 &&
      _rating <= 5 &&
      _languages.contains(_language) &&
      _controller.text.trim().length >= 3 &&
      _controller.text.trim().length <= 2000;

  String get _accessMessage {
    if (!AuthService.isLoggedIn) {
      return 'Please log in with a Customer account '
          'before submitting a review.';
    }

    if (!AuthService.isProfileVerified) {
      return 'Unable to verify your account permissions. '
          'Please refresh your profile or log in again.';
    }

    if (!AuthService.isCustomer) {
      return 'Only Customer accounts can submit '
          'ratings and reviews. Your account has '
          'read-only access to community feedback.';
    }

    if (AuthService.token != _sessionToken ||
        AuthService.baseUrl != _sessionUrl) {
      return 'Your account session has changed. '
          'Please close and reopen the review form.';
    }

    return 'You do not have permission '
        'to submit this review.';
  }

  // ==========================================================
  // INTERACTIVE RATING EXPRESSIONS
  // ==========================================================

  static const List<String> _ratingFaces = [
    '😶',
    '😞',
    '🙁',
    '😐',
    '😊',
    '😍',
  ];

  static const List<String> _ratingLabels = [
    'Tap a star to rate',
    'Very Poor',
    'Poor',
    'Average',
    'Very Good',
    'Excellent!',
  ];

  // ==========================================================
  // DYNAMIC LANGUAGE PLACEHOLDER
  // ==========================================================

  String get _placeholder {
    switch (_language) {
      case 'Tagalog':
        return 'Ibahagi ang iyong karanasan...';

      case 'English':
        return 'Tell us about your experience...';

      case 'Mixed':
        return 'Share your experience using Bisaya, '
            'Tagalog, English, or a combination...';

      default:
        return 'I-share ang imong kasinatian dinhi...';
    }
  }

  @override
  void dispose() {
    _controller.dispose();

    super.dispose();
  }

  // ==========================================================
  // CUSTOMER REVIEW SUBMISSION
  //
  // Backend performs the final role authorization
  // and actual machine learning sentiment prediction.
  // ==========================================================

  Future<void> _submit() async {
    if (_saving) return;

    // RBAC: Validate current account permissions.

    if (!_hasPermission) {
      setState(() {
        _error = _accessMessage;
      });

      return;
    }

    // Validate rating.

    if (_rating < 1 || _rating > 5) {
      setState(() {
        _error = 'Please select your star rating.';
      });

      return;
    }

    // Validate review text.

    final text = _controller.text.trim();

    if (text.length < 3) {
      setState(() {
        _error =
            'Please write at least 3 characters.';
      });

      return;
    }

    if (text.length > 2000) {
      setState(() {
        _error =
            'Maximum of 2000 characters.';
      });

      return;
    }

    // Validate selected language.

    if (!_languages.contains(_language)) {
      setState(() {
        _error =
            'Please select a valid review language.';
      });

      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      // ReviewService also performs customer-only validation.

      final review =
          await _reviewService.submitReview(
        entityType: widget.entityType,

        entityId: widget.entityId,

        text: text,

        rating: _rating,

        language: _language,
      );

      if (!mounted) return;

      // Check that the same customer session is still active.

      if (!_hasPermission) {
        setState(() {
          _saving = false;
          _error = _accessMessage;
        });

        return;
      }

      setState(() {
        _saving = false;
      });

      // Return the actual backend review to ReviewsSection.

      Navigator.of(context).pop(review);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst(
          'Exception: ',
          '',
        );

        _saving = false;
      });
    }
  }

  // ==========================================================
  // MAIN RESPONSIVE BOTTOM SHEET
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final keyboardHeight =
        MediaQuery.viewInsetsOf(context).bottom;

    return PopScope(
      canPop: !_saving,

      child: AnimatedPadding(
        duration: const Duration(
          milliseconds: 180,
        ),

        curve: Curves.easeOut,

        padding: EdgeInsets.only(
          bottom: keyboardHeight,
        ),

        child: Material(
          color: AppTheme.surface,

          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(28),
          ),

          clipBehavior: Clip.antiAlias,

          child: SafeArea(
            top: false,

            child: SingleChildScrollView(
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,

              child: Column(
                mainAxisSize: MainAxisSize.min,

                crossAxisAlignment:
                    CrossAxisAlignment.stretch,

                children: [
                  _buildHeader(context),

                  Padding(
                    padding: const EdgeInsets.all(20),

                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.stretch,

                      children: [
                        // RBAC: Display access warning if
                        // the customer session is unavailable.

                        if (!_hasPermission) ...[
                          _buildAccessWarning(),

                          const SizedBox(height: 18),
                        ],

                        _buildRatingSelector(),

                        const SizedBox(height: 20),

                        const Divider(
                          color: AppTheme.borderLight,
                        ),

                        const SizedBox(height: 14),

                        _buildLanguageSelector(),

                        const SizedBox(height: 20),

                        _buildCommentField(),

                        const SizedBox(height: 16),

                        _buildAiNotice(),

                        if (_error != null) ...[
                          const SizedBox(height: 14),

                          _buildErrorMessage(),
                        ],

                        if (_saving) ...[
                          const SizedBox(height: 16),

                          _buildProcessingState(),
                        ],

                        const SizedBox(height: 18),

                        _buildSubmitButton(),

                        const SizedBox(height: 10),

                        const Text(
                          'Please share honest and '
                          'relevant feedback.',

                          textAlign: TextAlign.center,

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
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // PREMIUM EMERALD HEADER
  // ==========================================================

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        22,
        12,
        16,
        24,
      ),

      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Center(
            child: Container(
              width: 40,

              height: 4,

              decoration: BoxDecoration(
                color: Colors.white.withValues(
                  alpha: 0.40,
                ),

                borderRadius: AppTheme.pillRadius,
              ),
            ),
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Container(
                width: 46,

                height: 46,

                decoration: BoxDecoration(
                  color: Colors.white.withValues(
                    alpha: 0.12,
                  ),

                  borderRadius:
                      AppTheme.mediumRadius,
                ),

                child: const Icon(
                  Icons.rate_review_outlined,

                  color: AppTheme.gold,

                  size: 25,
                ),
              ),

              const Spacer(),

              IconButton(
                tooltip: 'Close review form',

                onPressed: _saving
                    ? null
                    : () {
                        Navigator.of(context).pop();
                      },

                icon: const Icon(
                  Icons.close_rounded,

                  color: Colors.white,

                  size: 25,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          const Text(
            'YOUR VOICE MATTERS',

            style: TextStyle(
              color: AppTheme.gold,

              fontSize: 10,

              letterSpacing: 1.3,

              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 7),

          const Text(
            'Share your experience',

            style: TextStyle(
              fontSize: 25,

              fontWeight: FontWeight.w800,

              letterSpacing: -0.7,

              color: Colors.white,

              height: 1.2,
            ),
          ),

          const SizedBox(height: 7),

          const Text(
            'Your feedback helps our Caraga community '
            'discover better venues and vendors.',

            style: TextStyle(
              color: Color(0xFFD4EAE4),

              fontSize: 12,

              height: 1.5,
            ),
          ),

          // ==================================================
          // CUSTOMER ACCOUNT INDICATOR
          // ==================================================

          if (_hasPermission) ...[
            const SizedBox(height: 14),

            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 7,
              ),

              decoration: BoxDecoration(
                color: Colors.white.withValues(
                  alpha: 0.10,
                ),

                borderRadius: AppTheme.pillRadius,

                border: Border.all(
                  color: Colors.white.withValues(
                    alpha: 0.18,
                  ),
                ),
              ),

              child: const Row(
                mainAxisSize: MainAxisSize.min,

                children: [
                  Icon(
                    Icons.person_outline_rounded,

                    color: AppTheme.gold,

                    size: 16,
                  ),

                  SizedBox(width: 6),

                  Text(
                    'Customer Account',

                    style: TextStyle(
                      color: Colors.white,

                      fontSize: 11,

                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================================
  // ANIMATED EMOJI AND STAR RATING
  // ==========================================================

  Widget _buildRatingSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 20,
      ),

      decoration: BoxDecoration(
        gradient: AppTheme.softGradient,

        borderRadius: AppTheme.largeRadius,

        border: Border.all(
          color: AppTheme.border,
        ),
      ),

      child: Column(
        children: [
          const Text(
            'How was your experience?',

            textAlign: TextAlign.center,

            style: TextStyle(
              color: AppTheme.textDark,

              fontSize: 15,

              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 14),

          // Animated facial expression.

          AnimatedSwitcher(
            duration: const Duration(
              milliseconds: 250,
            ),

            transitionBuilder: (
              child,
              animation,
            ) {
              return ScaleTransition(
                scale: animation,

                child: FadeTransition(
                  opacity: animation,

                  child: child,
                ),
              );
            },

            child: Text(
              _ratingFaces[_rating],

              key: ValueKey<int>(_rating),

              style: const TextStyle(
                fontSize: 58,
              ),
            ),
          ),

          const SizedBox(height: 10),

          // Responsive interactive stars.

          LayoutBuilder(
            builder: (context, constraints) {
              final buttonWidth =
                  (constraints.maxWidth / 5)
                      .clamp(30.0, 52.0)
                      .toDouble();

              return Wrap(
                alignment: WrapAlignment.center,

                children: List.generate(
                  5,

                  (index) {
                    final value = index + 1;

                    final selected =
                        value <= _rating;

                    return SizedBox(
                      width: buttonWidth,

                      height: 50,

                      child: IconButton(
                        tooltip: 'Rate $value out of 5',

                        padding: EdgeInsets.zero,

                        // RBAC: Disable unauthorized rating.

                        onPressed:
                            _saving || !_hasPermission
                                ? null
                                : () {
                                    setState(() {
                                      _rating = value;

                                      _error = null;
                                    });
                                  },

                        icon: AnimatedSwitcher(
                          duration: const Duration(
                            milliseconds: 150,
                          ),

                          child: Icon(
                            selected
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,

                            key: ValueKey(
                              '$value-$selected',
                            ),

                            color: selected
                                ? const Color(
                                    0xFFE5A52C,
                                  )
                                : const Color(
                                    0xFF9CB6A7,
                                  ),

                            size: buttonWidth * 0.80,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),

          const SizedBox(height: 8),

          AnimatedSwitcher(
            duration: const Duration(
              milliseconds: 200,
            ),

            child: Text(
              _rating == 0
                  ? _ratingLabels[0]
                  : '$_rating/5 — '
                      '${_ratingLabels[_rating]}',

              key: ValueKey<String>(
                'rating-$_rating',
              ),

              textAlign: TextAlign.center,

              style: TextStyle(
                color: _rating == 0
                    ? AppTheme.textMuted
                    : AppTheme.primary,

                fontSize: 14,

                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // FOUR LANGUAGE BUTTONS
  // BISAYA / TAGALOG / ENGLISH / MIXED
  // ==========================================================

  Widget _buildLanguageSelector() {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,

      children: [
        const Text(
          'Choose your language',

          style: TextStyle(
            color: AppTheme.textDark,

            fontSize: 14,

            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 5),

        const Text(
          'Select the language used in your comment.',

          style: TextStyle(
            color: AppTheme.textMuted,

            fontSize: 11.5,
          ),
        ),

        const SizedBox(height: 12),

        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 10.0;

            final itemWidth =
                constraints.maxWidth >= 240
                    ? (constraints.maxWidth - gap) / 2
                    : constraints.maxWidth;

            return Wrap(
              spacing: gap,

              runSpacing: gap,

              children: [
                for (final language in _languages)
                  SizedBox(
                    width: itemWidth,

                    child: _buildLanguageButton(
                      language,
                    ),
                  ),
              ],
            );
          },
        ),

        if (_language == 'Mixed') ...[
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(10),

            decoration: const BoxDecoration(
              color: AppTheme.primaryLight,

              borderRadius: AppTheme.smallRadius,
            ),

            child: const Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Icon(
                  Icons.translate_rounded,

                  color: AppTheme.primary,

                  size: 18,
                ),

                SizedBox(width: 8),

                Expanded(
                  child: Text(
                    'You can combine Bisaya, Tagalog '
                    'and English in one review.',

                    style: TextStyle(
                      color: AppTheme.primary,

                      fontSize: 11,

                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ==========================================================
  // INDIVIDUAL LANGUAGE BUTTON
  // ==========================================================

  Widget _buildLanguageButton(String language) {
    final selected = _language == language;

    final foreground = selected
        ? Colors.white
        : AppTheme.primary;

    return Semantics(
      selected: selected,

      button: true,

      child: Material(
        color: Colors.transparent,

        borderRadius: AppTheme.mediumRadius,

        child: InkWell(
          borderRadius: AppTheme.mediumRadius,

          // RBAC: Disable language selection
          // when account permission is unavailable.

          onTap: _saving || !_hasPermission
              ? null
              : () {
                  setState(() {
                    _language = language;

                    _error = null;
                  });
                },

          child: AnimatedContainer(
            duration: const Duration(
              milliseconds: 180,
            ),

            constraints: const BoxConstraints(
              minHeight: 52,
            ),

            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),

            decoration: BoxDecoration(
              color: selected
                  ? AppTheme.primary
                  : AppTheme.surfaceContainerLow,

              borderRadius: AppTheme.mediumRadius,

              border: Border.all(
                color: selected
                    ? AppTheme.primary
                    : AppTheme.border,
              ),
            ),

            child: Row(
              children: [
                Icon(
                  language == 'Mixed'
                      ? Icons.translate_rounded
                      : Icons.chat_bubble_outline,

                  color: foreground,

                  size: 18,
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    language,

                    style: TextStyle(
                      color: foreground,

                      fontSize: 12,

                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),

                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,

                    size: 16,

                    color: Colors.white,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // COMMENT TEXT FIELD
  // ==========================================================

  Widget _buildCommentField() {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        const Text(
          'Write your comment',

          style: TextStyle(
            color: AppTheme.textDark,

            fontSize: 14,

            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 6),

        const Text(
          'Tell us what you liked or what could be improved.',

          style: TextStyle(
            color: AppTheme.textMuted,

            fontSize: 11.5,

            height: 1.5,
          ),
        ),

        const SizedBox(height: 10),

        TextField(
          controller: _controller,

          // RBAC: Customer-only text input.

          enabled: !_saving && _hasPermission,

          minLines: 4,

          maxLines: 6,

          maxLength: 2000,

          keyboardType: TextInputType.multiline,

          textInputAction: TextInputAction.newline,

          onChanged: (_) {
            setState(() {
              _error = null;
            });
          },

          style: const TextStyle(
            color: AppTheme.textDark,

            fontSize: 13.5,

            height: 1.6,
          ),

          decoration: InputDecoration(
            hintText: _placeholder,

            hintStyle: const TextStyle(
              color: AppTheme.textMuted,

              fontSize: 12.5,

              height: 1.5,
            ),

            filled: true,

            fillColor: AppTheme.surfaceSoft,

            contentPadding:
                const EdgeInsets.all(16),

            border: const OutlineInputBorder(
              borderRadius: AppTheme.mediumRadius,

              borderSide: BorderSide(
                color: AppTheme.border,
              ),
            ),

            enabledBorder:
                const OutlineInputBorder(
              borderRadius: AppTheme.mediumRadius,

              borderSide: BorderSide(
                color: AppTheme.border,
              ),
            ),

            focusedBorder:
                const OutlineInputBorder(
              borderRadius: AppTheme.mediumRadius,

              borderSide: BorderSide(
                color: AppTheme.primary,

                width: 1.5,
              ),
            ),

            disabledBorder:
                const OutlineInputBorder(
              borderRadius: AppTheme.mediumRadius,

              borderSide: BorderSide(
                color: AppTheme.borderLight,
              ),
            ),

            counterStyle: const TextStyle(
              fontSize: 10.5,

              color: AppTheme.textMuted,
            ),
          ),
        ),

        const Text(
          'Minimum of 3 characters.',

          style: TextStyle(
            color: AppTheme.textMuted,

            fontSize: 10.5,
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // AI SENTIMENT ANALYSIS NOTICE
  // ==========================================================

  Widget _buildAiNotice() {
    return Container(
      padding: const EdgeInsets.all(14),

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
            width: 40,

            height: 40,

            decoration: const BoxDecoration(
              color: AppTheme.primaryLight,

              borderRadius: AppTheme.smallRadius,
            ),

            child: const Icon(
              Icons.auto_awesome_rounded,

              size: 23,

              color: AppTheme.primary,
            ),
          ),

          const SizedBox(width: 11),

          const Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Text(
                  'AI-Powered Sentiment Analysis',

                  style: TextStyle(
                    color: AppTheme.primary,

                    fontSize: 12,

                    fontWeight: FontWeight.w800,
                  ),
                ),

                SizedBox(height: 6),

                Text(
                  'Your written feedback will be analyzed '
                  'automatically and classified as positive, '
                  'neutral, or negative.',

                  style: TextStyle(
                    fontSize: 11.5,

                    color: AppTheme.textBody,

                    height: 1.5,
                  ),
                ),

                SizedBox(height: 7),

                Text(
                  'Your star rating and the AI sentiment '
                  'prediction are separate measures.',

                  style: TextStyle(
                    fontSize: 11,

                    color: AppTheme.textMuted,

                    height: 1.5,
                  ),
                ),

                SizedBox(height: 10),

                Wrap(
                  spacing: 5,

                  runSpacing: 5,

                  children: [
                    _SentimentLabel(
                      label: 'Positive',

                      color: AppTheme.success,

                      icon: Icons.sentiment_satisfied_alt,
                    ),

                    _SentimentLabel(
                      label: 'Neutral',

                      color: Color(0xFF64748B),

                      icon: Icons.sentiment_neutral,
                    ),

                    _SentimentLabel(
                      label: 'Negative',

                      color: AppTheme.danger,

                      icon: Icons.sentiment_dissatisfied,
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

  // ==========================================================
  // ROLE-BASED ACCESS WARNING
  // ==========================================================

  Widget _buildAccessWarning() {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: const BoxDecoration(
        color: AppTheme.dangerLight,

        borderRadius: AppTheme.mediumRadius,
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          const Icon(
            Icons.lock_outline_rounded,

            color: AppTheme.danger,

            size: 21,
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                const Text(
                  'Review Access Restricted',

                  style: TextStyle(
                    color: AppTheme.danger,

                    fontSize: 13,

                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  _accessMessage,

                  style: const TextStyle(
                    color: AppTheme.danger,

                    fontSize: 12,

                    height: 1.5,

                    fontWeight: FontWeight.w600,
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
  // SUBMISSION ERROR
  // ==========================================================

  Widget _buildErrorMessage() {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: const BoxDecoration(
        color: AppTheme.dangerLight,

        borderRadius: AppTheme.mediumRadius,
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          const Icon(
            Icons.error_outline_rounded,

            color: AppTheme.danger,

            size: 20,
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              _error!,

              style: const TextStyle(
                color: AppTheme.danger,

                fontSize: 12,

                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // AI PROCESSING LOADING STATE
  // ==========================================================

  Widget _buildProcessingState() {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: const BoxDecoration(
        color: AppTheme.primaryLight,

        borderRadius: AppTheme.mediumRadius,
      ),

      child: Column(
        children: [
          const Icon(
            Icons.psychology_outlined,

            color: AppTheme.primary,

            size: 30,
          ),

          const SizedBox(height: 10),

          const Text(
            'Analyzing your feedback...',

            style: TextStyle(
              color: AppTheme.primary,

              fontSize: 13,

              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 7),

          const Text(
            'The system is processing your review.',

            textAlign: TextAlign.center,

            style: TextStyle(
              color: AppTheme.textBody,

              fontSize: 11.5,
            ),
          ),

          const SizedBox(height: 12),

          ClipRRect(
            borderRadius: AppTheme.pillRadius,

            child: const LinearProgressIndicator(
              minHeight: 6,

              color: AppTheme.primary,

              backgroundColor: AppTheme.surface,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // PREMIUM SUBMIT BUTTON
  // ==========================================================

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,

      child: ElevatedButton.icon(
        // RBAC: Enable only for valid Customer sessions.

        onPressed: _canSubmit
            ? _submit
            : null,

        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primary,

          foregroundColor: Colors.white,

          disabledBackgroundColor:
              const Color(0xFFA1BBAA),

          disabledForegroundColor:
              Colors.white,

          elevation: 0,

          minimumSize: const Size(0, 54),

          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 15,
          ),

          shape: const RoundedRectangleBorder(
            borderRadius: AppTheme.mediumRadius,
          ),
        ),

        icon: _saving
            ? const SizedBox(
                width: 19,

                height: 19,

                child: CircularProgressIndicator(
                  color: Colors.white,

                  strokeWidth: 2,
                ),
              )
            : Icon(
                _hasPermission
                    ? Icons.send_rounded
                    : Icons.lock_outline_rounded,

                size: 19,
              ),

        label: Text(
          _saving
              ? 'Analyzing Review...'
              : !_hasPermission
                  ? 'Customer Access Required'
                  : 'Submit Review',

          style: const TextStyle(
            fontSize: 14,

            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

// ============================================================
// SMALL SENTIMENT INFORMATION LABEL
// ============================================================

class _SentimentLabel extends StatelessWidget {
  final String label;

  final Color color;

  final IconData icon;

  const _SentimentLabel({
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 5,
      ),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),

        borderRadius: AppTheme.pillRadius,
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(
            icon,

            color: color,

            size: 13,
          ),

          const SizedBox(width: 4),

          Text(
            label,

            style: TextStyle(
              color: color,

              fontSize: 9.5,

              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}