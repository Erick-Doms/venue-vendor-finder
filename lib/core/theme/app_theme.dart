import 'package:flutter/material.dart';

class AppTheme {
  // ==========================================================
  // PREMIUM EMERALD AND SAGE GREEN PALETTE
  // ==========================================================

  static const Color primary = Color(0xFF064E45);
  static const Color primaryDark = Color(0xFF033B35);
  static const Color primaryLight = Color(0xFFCDEBDD);

  static const Color accent = Color(0xFF956023);
  static const Color teal = Color(0xFF087F70);
  static const Color gold = Color(0xFFD4A76A);
  static const Color goldLight = Color(0xFFF5EBDD);

  // ==========================================================
  // GREEN-TINTED BACKGROUNDS AND SURFACES
  // ==========================================================

  static const Color background = Color(0xFFDCEDE3);

  static const Color surface = Color(0xFFF0F8F3);

  static const Color surfaceSoft = Color(0xFFE8F4EC);

  static const Color surfaceContainer =
      Color(0xFFD2E8DA);

  static const Color surfaceContainerLow =
      Color(0xFFE5F2E9);

  // ==========================================================
  // TEXT COLORS
  // ==========================================================

  static const Color textDark = Color(0xFF142C2A);
  static const Color textBody = Color(0xFF40534F);
  static const Color textMuted = Color(0xFF526B60);

  // ==========================================================
  // BORDER COLORS
  // ==========================================================

  static const Color border = Color(0xFFBFD8CA);
  static const Color borderLight = Color(0xFFD2E6D9);

  // ==========================================================
  // STATUS COLORS
  // ==========================================================

  static const Color danger = Color(0xFFBA1A1A);
  static const Color success = Color(0xFF16834A);
  static const Color warning = Color(0xFFB7791F);
  static const Color info = Color(0xFF2563EB);

  static const Color successLight = Color(0xFFE5F7EC);
  static const Color dangerLight = Color(0xFFFDEBEC);
  static const Color warningLight = Color(0xFFFFF4DD);
  static const Color infoLight = Color(0xFFEAF2FF);

  // ==========================================================
  // REUSABLE GRADIENTS
  // ==========================================================

  static const LinearGradient primaryGradient =
      LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF033B35),
      Color(0xFF064E45),
      Color(0xFF087F70),
    ],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient softGradient =
      LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFF0F8F3),
      Color(0xFFD2E8DA),
    ],
  );

  static const LinearGradient goldGradient =
      LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFF5EBDD),
      Color(0xFFD4A76A),
    ],
  );

  static const LinearGradient darkGradient =
      LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF142C2A),
      Color(0xFF064E45),
    ],
  );

  static const LinearGradient backgroundGradient =
      LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFE5F3EA),
      Color(0xFFDCEDE3),
      Color(0xFFC9E4D5),
    ],
  );

  // ==========================================================
  // REUSABLE BORDER RADIUS
  // ==========================================================

  static const BorderRadius smallRadius =
      BorderRadius.all(Radius.circular(10));

  static const BorderRadius mediumRadius =
      BorderRadius.all(Radius.circular(16));

  static const BorderRadius largeRadius =
      BorderRadius.all(Radius.circular(22));

  static const BorderRadius extraLargeRadius =
      BorderRadius.all(Radius.circular(28));

  static const BorderRadius pillRadius =
      BorderRadius.all(Radius.circular(100));

  // ==========================================================
  // REUSABLE SPACING
  // ==========================================================

  static const double spacingXS = 4;
  static const double spacingSM = 8;
  static const double spacingMD = 16;
  static const double spacingLG = 24;
  static const double spacingXL = 32;
  static const double spacingXXL = 48;

  // ==========================================================
  // REUSABLE SHADOWS
  // ==========================================================

  static const List<BoxShadow> softShadow = [
    BoxShadow(
      color: Color(0x12064E45),
      blurRadius: 20,
      spreadRadius: 0,
      offset: Offset(0, 6),
    ),
  ];

  static const List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Color(0x16064E45),
      blurRadius: 24,
      spreadRadius: 0,
      offset: Offset(0, 8),
    ),
    BoxShadow(
      color: Color(0x06000000),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
  ];

  static const List<BoxShadow> floatingShadow = [
    BoxShadow(
      color: Color(0x25064E45),
      blurRadius: 30,
      spreadRadius: 0,
      offset: Offset(0, 10),
    ),
  ];

  // ==========================================================
  // REUSABLE PREMIUM CARD
  // ==========================================================

  static BoxDecoration premiumCard({
    Color color = surface,
    double radius = 22,
    bool showShadow = true,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderLight,
        width: 1,
      ),
      boxShadow: showShadow
          ? cardShadow
          : const <BoxShadow>[],
    );
  }

  // ==========================================================
  // REUSABLE GRADIENT CARD
  // ==========================================================

  static BoxDecoration gradientCard({
    double radius = 24,
  }) {
    return BoxDecoration(
      gradient: primaryGradient,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: floatingShadow,
    );
  }

  // ==========================================================
  // GLOBAL APPLICATION THEME
  // ==========================================================

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.light,

      primary: primary,
      onPrimary: Colors.white,

      primaryContainer: primaryLight,
      onPrimaryContainer: primaryDark,

      secondary: accent,
      onSecondary: Colors.white,

      secondaryContainer: goldLight,
      onSecondaryContainer: textDark,

      tertiary: teal,
      onTertiary: Colors.white,

      surface: surface,
      onSurface: textDark,

      error: danger,
      onError: Colors.white,

      outline: border,
      outlineVariant: borderLight,
    );

    final base = ThemeData.light(
      useMaterial3: true,
    ).textTheme;

    OutlineInputBorder outline(
      Color color, [
      double width = 1.0,
    ]) {
      return OutlineInputBorder(
        borderRadius: mediumRadius,
        borderSide: BorderSide(
          color: color,
          width: width,
        ),
      );
    }

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,

      colorScheme: scheme,

      primaryColor: primary,

      scaffoldBackgroundColor: background,

      canvasColor: surface,

      cardColor: surface,

      splashColor: primary.withValues(
        alpha: 0.08,
      ),

      highlightColor: primary.withValues(
        alpha: 0.04,
      ),

      // ======================================================
      // PREMIUM TYPOGRAPHY
      // ======================================================

      textTheme: base.copyWith(
        displayLarge: base.displayLarge?.copyWith(
          fontSize: 48,
          fontWeight: FontWeight.w800,
          color: textDark,
          letterSpacing: -1.8,
          height: 1.1,
        ),

        displayMedium: base.displayMedium?.copyWith(
          fontSize: 40,
          fontWeight: FontWeight.w800,
          color: textDark,
          letterSpacing: -1.4,
          height: 1.12,
        ),

        displaySmall: base.displaySmall?.copyWith(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          color: textDark,
          letterSpacing: -1,
          height: 1.15,
        ),

        headlineLarge: base.headlineLarge?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: textDark,
          letterSpacing: -0.8,
        ),

        headlineMedium:
            base.headlineMedium?.copyWith(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: textDark,
          letterSpacing: -0.6,
        ),

        headlineSmall:
            base.headlineSmall?.copyWith(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          color: textDark,
          letterSpacing: -0.4,
        ),

        titleLarge: base.titleLarge?.copyWith(
          fontSize: 19,
          fontWeight: FontWeight.w800,
          color: textDark,
          letterSpacing: -0.3,
        ),

        titleMedium: base.titleMedium?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: textDark,
        ),

        titleSmall: base.titleSmall?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: textDark,
        ),

        bodyLarge: base.bodyLarge?.copyWith(
          fontSize: 15,
          color: textBody,
          height: 1.5,
        ),

        bodyMedium: base.bodyMedium?.copyWith(
          fontSize: 13.5,
          color: textBody,
          height: 1.45,
        ),

        bodySmall: base.bodySmall?.copyWith(
          fontSize: 12,
          color: textMuted,
          height: 1.4,
        ),

        labelLarge: base.labelLarge?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),

        labelMedium: base.labelMedium?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),

        labelSmall: base.labelSmall?.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),

      // ======================================================
      // APP BAR
      // ======================================================

      appBarTheme: const AppBarTheme(
        backgroundColor: primary,

        foregroundColor: Colors.white,

        surfaceTintColor: Colors.transparent,

        elevation: 0,

        scrolledUnderElevation: 0,

        centerTitle: false,

        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          letterSpacing: -0.4,
        ),

        iconTheme: IconThemeData(
          color: Colors.white,
          size: 22,
        ),
      ),

      // ======================================================
      // PREMIUM GREEN-TINTED CARDS
      // ======================================================

      cardTheme: const CardThemeData(
        color: surface,

        surfaceTintColor: Colors.transparent,

        shadowColor: Color(0x18064E45),

        elevation: 1.5,

        margin: EdgeInsets.zero,

        shape: RoundedRectangleBorder(
          borderRadius: largeRadius,
          side: BorderSide(
            color: borderLight,
            width: 1,
          ),
        ),
      ),

      // ======================================================
      // INPUT FIELDS AND SEARCH BARS
      // ======================================================

      inputDecorationTheme: InputDecorationTheme(
        filled: true,

        fillColor: surfaceSoft,

        contentPadding:
            const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),

        hintStyle: const TextStyle(
          fontSize: 13,
          color: textMuted,
          fontWeight: FontWeight.w400,
        ),

        labelStyle: const TextStyle(
          fontSize: 13,
          color: textMuted,
          fontWeight: FontWeight.w500,
        ),

        floatingLabelStyle: const TextStyle(
          color: primary,
          fontWeight: FontWeight.w600,
        ),

        prefixIconColor: textMuted,

        suffixIconColor: textMuted,

        border: outline(border),

        enabledBorder: outline(border),

        focusedBorder: outline(primary, 1.6),

        errorBorder: outline(danger, 1.2),

        focusedErrorBorder: outline(danger, 1.6),

        disabledBorder: outline(borderLight),

        errorStyle: const TextStyle(
          fontSize: 12,
          color: danger,
        ),
      ),

      // ======================================================
      // ELEVATED BUTTONS
      // ======================================================

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,

          foregroundColor: Colors.white,

          disabledBackgroundColor: borderLight,

          disabledForegroundColor: textMuted,

          shadowColor: Colors.transparent,

          elevation: 0,

          minimumSize: const Size(0, 48),

          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 14,
          ),

          shape: const RoundedRectangleBorder(
            borderRadius: mediumRadius,
          ),

          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.15,
          ),
        ),
      ),

      // ======================================================
      // FILLED BUTTONS
      // ======================================================

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,

          foregroundColor: Colors.white,

          minimumSize: const Size(0, 48),

          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 14,
          ),

          shape: const RoundedRectangleBorder(
            borderRadius: mediumRadius,
          ),

          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      // ======================================================
      // OUTLINED BUTTONS
      // ======================================================

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,

          backgroundColor: Colors.transparent,

          side: const BorderSide(
            color: primary,
            width: 1.2,
          ),

          minimumSize: const Size(0, 48),

          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 12,
          ),

          shape: const RoundedRectangleBorder(
            borderRadius: mediumRadius,
          ),

          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      // ======================================================
      // TEXT BUTTONS
      // ======================================================

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,

          shape: const RoundedRectangleBorder(
            borderRadius: smallRadius,
          ),

          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      // ======================================================
      // FILTER CHIPS
      // ======================================================

      chipTheme: const ChipThemeData(
        backgroundColor: surface,

        selectedColor: primaryLight,

        disabledColor: surfaceContainerLow,

        checkmarkColor: primary,

        side: BorderSide(
          color: border,
        ),

        labelStyle: TextStyle(
          color: textDark,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),

        secondaryLabelStyle: TextStyle(
          color: primary,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),

        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 8,
        ),

        shape: RoundedRectangleBorder(
          borderRadius: pillRadius,
        ),
      ),

      // ======================================================
      // DESKTOP NAVIGATION RAIL
      // ======================================================

      navigationRailTheme:
          const NavigationRailThemeData(
        backgroundColor: surface,

        indicatorColor: primaryLight,

        indicatorShape: RoundedRectangleBorder(
          borderRadius: mediumRadius,
        ),

        selectedIconTheme: IconThemeData(
          color: primary,
          size: 23,
        ),

        unselectedIconTheme: IconThemeData(
          color: textMuted,
          size: 22,
        ),

        selectedLabelTextStyle: TextStyle(
          color: primary,
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
        ),

        unselectedLabelTextStyle: TextStyle(
          color: textMuted,
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
        ),

        elevation: 0,
      ),

      // ======================================================
      // MOBILE MATERIAL 3 NAVIGATION BAR
      // ======================================================

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,

        surfaceTintColor: Colors.transparent,

        indicatorColor: primaryLight,

        elevation: 0,

        height: 68,

        indicatorShape:
            const RoundedRectangleBorder(
          borderRadius: mediumRadius,
        ),

        labelTextStyle:
            WidgetStateProperty.resolveWith<TextStyle>(
          (states) {
            final selected = states.contains(
              WidgetState.selected,
            );

            return TextStyle(
              fontSize: 11,
              fontWeight: selected
                  ? FontWeight.w800
                  : FontWeight.w500,
              color: selected
                  ? primary
                  : textMuted,
            );
          },
        ),

        iconTheme:
            WidgetStateProperty.resolveWith<IconThemeData>(
          (states) {
            final selected = states.contains(
              WidgetState.selected,
            );

            return IconThemeData(
              color: selected
                  ? primary
                  : textMuted,
              size: 23,
            );
          },
        ),
      ),

      // ======================================================
      // LEGACY BOTTOM NAVIGATION
      // ======================================================

      bottomNavigationBarTheme:
          const BottomNavigationBarThemeData(
        backgroundColor: surface,

        selectedItemColor: primary,

        unselectedItemColor: textMuted,

        type: BottomNavigationBarType.fixed,

        selectedLabelStyle: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),

        unselectedLabelStyle: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),

        elevation: 0,
      ),

      // ======================================================
      // DIALOGS AND POPUP WINDOWS
      // ======================================================

      dialogTheme: const DialogThemeData(
        backgroundColor: surface,

        surfaceTintColor: Colors.transparent,

        shape: RoundedRectangleBorder(
          borderRadius: extraLargeRadius,
        ),

        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: textDark,
        ),

        contentTextStyle: TextStyle(
          fontSize: 14,
          color: textBody,
          height: 1.5,
        ),
      ),

      // ======================================================
      // MOBILE BOTTOM SHEETS
      // ======================================================

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,

        modalBackgroundColor: surface,

        surfaceTintColor: Colors.transparent,

        showDragHandle: true,

        dragHandleColor: border,

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(28),
          ),
        ),
      ),

      // ======================================================
      // SNACKBAR NOTIFICATIONS
      // ======================================================

      snackBarTheme: const SnackBarThemeData(
        backgroundColor: textDark,

        contentTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),

        behavior: SnackBarBehavior.floating,

        shape: RoundedRectangleBorder(
          borderRadius: mediumRadius,
        ),

        elevation: 4,
      ),

      // ======================================================
      // FLOATING ACTION BUTTONS
      // ======================================================

      floatingActionButtonTheme:
          const FloatingActionButtonThemeData(
        backgroundColor: primary,

        foregroundColor: Colors.white,

        elevation: 3,

        shape: RoundedRectangleBorder(
          borderRadius: largeRadius,
        ),
      ),

      // ======================================================
      // PROGRESS INDICATORS
      // ======================================================

      progressIndicatorTheme:
          const ProgressIndicatorThemeData(
        color: primary,

        linearTrackColor: primaryLight,
      ),

      // ======================================================
      // TEXT SELECTION
      // ======================================================

      textSelectionTheme:
          const TextSelectionThemeData(
        cursorColor: primary,

        selectionColor: primaryLight,

        selectionHandleColor: primary,
      ),

      // ======================================================
      // GLOBAL ICONS
      // ======================================================

      iconTheme: const IconThemeData(
        color: textMuted,
        size: 22,
      ),

      // ======================================================
      // GLOBAL DIVIDER
      // ======================================================

      dividerTheme: const DividerThemeData(
        color: borderLight,

        space: 1,

        thickness: 1,
      ),
    );
  }
}