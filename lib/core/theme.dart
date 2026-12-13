part of dughry;

class DughryColors {
  static const Color skyBackground = Color(0xFFF4F0E6);
  static const Color skyBackgroundSoft = Color(0xFFFAF8F1);
  static const Color beigeSurface = Color(0xFFFFFDF7);
  static const Color beigeRaised = Color(0xFFE8DFC9);
  static const Color inkText = Color(0xFF1B3029);

  static const Color royalNavyDeep = Color(0xFF123B32);
  static const Color royalNavyMid = Color(0xFF1B5144);
  static const Color royalNavyCard = Color(0xFF245E50);
  static const Color royalNavySurface = Color(0xFF2E6B5A);

  static const Color goldPrimary = Color(0xFFB99A62);
  static const Color goldBright = Color(0xFFD5BD8A);
  static const Color goldMuted = Color(0xFF8B7044);

  static const Color silverPrimary = Color(0xFFE8DFC9);
  static const Color silverBright = Color(0xFFFAF8F1);
  static const Color silverMuted = Color(0xFFB8AA8F);

  static const Color crimsonRed = Color(0xFFE11D48);
  static const Color crimsonDark = Color(0xFF9F1239);

  static const Color textLight = Color(0xFFFFFDF7);
  static const Color textSecondary = Color(0xFFDDE7DF);
  static const Color borderSubtle = Color(0x332E5147);
  static const Color successGreen = Color(0xFF287A58);

  static const LinearGradient royalBackgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      skyBackgroundSoft,
      skyBackground,
      Color(0xFFE5F1F7),
    ],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [goldBright, goldPrimary, goldMuted],
  );

  static const LinearGradient silverGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      silverBright,
      silverPrimary,
      silverMuted,
    ],
  );

  // Preserve the established home-screen appearance and driver registration.
  static ThemeData get originalTheme => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: skyBackground,
    colorScheme: const ColorScheme.light(
      primary: royalNavyDeep,
      secondary: goldPrimary,
      error: crimsonRed,
      surface: Colors.white,
      onPrimary: Colors.white,
      onSurface: royalNavyDeep,
    ),
    fontFamily: 'Cairo',
    textTheme: const TextTheme(
      headlineMedium: TextStyle(color: royalNavyDeep, fontWeight: FontWeight.w800),
      titleLarge: TextStyle(color: royalNavyDeep, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(color: royalNavyDeep),
      bodyMedium: TextStyle(color: royalNavyMid),
    ),
  );

  // Unified visual system for every screen except home and driver registration.
  static ThemeData get unifiedPageTheme => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: skyBackground,
    colorScheme: const ColorScheme.light(
      primary: royalNavyDeep,
      onPrimary: Colors.white,
      secondary: goldPrimary,
      onSecondary: inkText,
      error: crimsonRed,
      onError: Colors.white,
      surface: Colors.white,
      onSurface: inkText,
    ),
    fontFamily: 'Cairo',
    textTheme: const TextTheme(
      headlineLarge: TextStyle(color: inkText, fontWeight: FontWeight.w900),
      headlineMedium: TextStyle(color: inkText, fontWeight: FontWeight.w800),
      titleLarge: TextStyle(color: inkText, fontWeight: FontWeight.w800),
      titleMedium: TextStyle(color: inkText, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(color: inkText),
      bodyMedium: TextStyle(color: inkText),
      labelLarge: TextStyle(color: inkText, fontWeight: FontWeight.w800),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: skyBackground,
      foregroundColor: inkText,
      elevation: 0,
      iconTheme: IconThemeData(color: inkText),
      titleTextStyle: TextStyle(color: inkText, fontSize: 18, fontWeight: FontWeight.w900, fontFamily: 'Cairo'),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: beigeSurface,
      labelStyle: const TextStyle(color: inkText, fontWeight: FontWeight.w700),
      hintStyle: const TextStyle(color: Color(0xFF6F675B)),
      prefixIconColor: inkText,
      suffixIconColor: inkText,
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: beigeRaised),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: beigeRaised),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: goldPrimary, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: MaterialStatePropertyAll(royalNavyDeep),
        foregroundColor: MaterialStatePropertyAll(Colors.white),
        textStyle: MaterialStatePropertyAll(TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: MaterialStatePropertyAll(beigeRaised),
        foregroundColor: MaterialStatePropertyAll(inkText),
        textStyle: MaterialStatePropertyAll(TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        foregroundColor: MaterialStatePropertyAll(inkText),
        backgroundColor: MaterialStatePropertyAll(beigeRaised),
        textStyle: MaterialStatePropertyAll(TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        backgroundColor: MaterialStatePropertyAll(beigeSurface),
        foregroundColor: MaterialStatePropertyAll(inkText),
      ),
    ),
    dividerTheme: const DividerThemeData(color: beigeRaised),
    listTileTheme: const ListTileThemeData(textColor: inkText, iconColor: goldPrimary),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: MaterialStatePropertyAll(beigeSurface),
        foregroundColor: MaterialStatePropertyAll(inkText),
        side: MaterialStatePropertyAll(BorderSide(color: beigeRaised)),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: royalNavyDeep,
      foregroundColor: Colors.white,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: royalNavyMid,
      contentTextStyle: TextStyle(color: Colors.white, fontFamily: 'Cairo', fontWeight: FontWeight.w700),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: skyBackground,
      titleTextStyle: TextStyle(color: inkText, fontSize: 20, fontWeight: FontWeight.w900, fontFamily: 'Cairo'),
      contentTextStyle: TextStyle(color: inkText, fontFamily: 'Cairo'),
    ),
    popupMenuTheme: const PopupMenuThemeData(
      color: beigeSurface,
      textStyle: TextStyle(color: inkText, fontFamily: 'Cairo'),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: royalNavyDeep,
      selectedItemColor: goldBright,
      unselectedItemColor: Colors.white70,
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: MaterialStateProperty.resolveWith((states) =>
        states.contains(MaterialState.selected) ? goldPrimary : beigeRaised),
      checkColor: const MaterialStatePropertyAll(inkText),
    ),
    radioTheme: RadioThemeData(
      fillColor: MaterialStateProperty.resolveWith((states) =>
        states.contains(MaterialState.selected) ? goldPrimary : inkText),
    ),
  );
}
