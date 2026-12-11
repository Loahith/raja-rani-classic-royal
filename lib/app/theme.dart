import 'package:material_ui/material_ui.dart';

/// Royal Indian palette and Material 3 theme for RAJA RANI : CLASSIC ROYAL.
class RoyalTheme {
  const RoyalTheme._();

  static const Color deepPurple = Color(0xFF240B46);
  static const Color royalPurple = Color(0xFF3E1874);
  static const Color velvetPurple = Color(0xFF56239A);
  static const Color plumSurface = Color(0xFF31125E);
  static const Color cardSurface = Color(0x66000000);

  static const Color royalGold = Color(0xFFFFD54F);
  static const Color brightGold = Color(0xFFFFE57F);
  static const Color amberGold = Color(0xFFFFB300);
  static const Color bronzeGold = Color(0xFFD48806);

  static const Color emeraldRoyal = Color(0xFF10B981);
  static const Color rubyRed = Color(0xFFC81E4A);
  static const Color turquoiseAccent = Color(0xFF2DD4BF);

  static const Color creamText = Color(0xFFFFF8E7);
  static const Color mutedLavender = Color(0xFFD5C4F0);
  static const Color emeraldSuccess = Color(0xFF4CAF50);
  static const Color crimsonAlert = Color(0xFFE57373);

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFF2D0E57),
      Color(0xFF1F093D),
      Color(0xFF15062B),
    ],
  );

  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFFE082),
      Color(0xFFFFCA28),
      Color(0xFFFFA000),
    ],
  );

  static const LinearGradient royalCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF4C2289),
      Color(0xFF351463),
    ],
  );

  static ThemeData buildTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: royalPurple,
      brightness: Brightness.dark,
      primary: royalGold,
      onPrimary: deepPurple,
      secondary: turquoiseAccent,
      onSecondary: deepPurple,
      surface: plumSurface,
      onSurface: creamText,
      error: crimsonAlert,
      onError: deepPurple,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme.copyWith(
        surfaceTint: Colors.transparent,
      ),
      scaffoldBackgroundColor: deepPurple,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: creamText,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: royalGold,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.black.withValues(alpha: 0.38),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: royalGold.withValues(alpha: 0.42),
            width: 1.2,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.black.withValues(alpha: 0.40),
        surfaceTintColor: Colors.transparent,
        selectedColor: royalGold,
        secondarySelectedColor: royalGold,
        side: BorderSide(
          color: royalGold.withValues(alpha: 0.35),
          width: 1.0,
        ),
        labelStyle: const TextStyle(
          color: creamText,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: const TextStyle(
          color: deepPurple,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Color(0xEE120422),
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xEE120422),
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: Color(0xFF3E1F57),
        contentTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: royalGold,
        closeIconColor: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.black.withValues(alpha: 0.40),
        labelStyle: const TextStyle(color: mutedLavender),
        hintStyle: TextStyle(color: mutedLavender.withValues(alpha: 0.6)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: royalGold.withValues(alpha: 0.4)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: royalGold.withValues(alpha: 0.35)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: royalGold, width: 2),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? deepPurple
              : mutedLavender;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? royalGold
              : deepPurple;
        }),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: royalGold,
        inactiveTrackColor: royalGold.withValues(alpha: 0.25),
        thumbColor: brightGold,
        overlayColor: royalGold.withValues(alpha: 0.2),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          color: royalGold,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.1,
        ),
        headlineMedium: TextStyle(
          color: creamText,
          fontWeight: FontWeight.w800,
        ),
        titleLarge: TextStyle(
          color: royalGold,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: TextStyle(
          color: creamText,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: TextStyle(color: creamText),
        bodyMedium: TextStyle(color: mutedLavender),
      ),
    );
  }
}
