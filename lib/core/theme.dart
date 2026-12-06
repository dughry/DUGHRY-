part of dughry;

class DughryColors {
  static const Color skyBackground = Color(0xFFEDF6FA);
  static const Color skyBackgroundSoft = Color(0xFFF6FBFD);
  static const Color beigeSurface = Color(0xFFFFF8EC);
  static const Color beigeRaised = Color(0xFFF2E5CF);
  static const Color inkText = Color(0xFF172A42);

  static const Color royalNavyDeep = Color(0xFF07142B);
  static const Color royalNavyMid = Color(0xFF0D254C);
  static const Color royalNavyCard = Color(0xFF122E5C);
  static const Color royalNavySurface = Color(0xFF17386E);

  static const Color goldPrimary = Color(0xFFD6B35A);
  static const Color goldBright = Color(0xFFF2D58A);
  static const Color goldMuted = Color(0xFF9C7936);

  static const Color silverPrimary = Color(0xFFD0D7E2);
  static const Color silverBright = Color(0xFFF4F7FB);
  static const Color silverMuted = Color(0xFF8C9BB0);

  static const Color crimsonRed = Color(0xFFE11D48);
  static const Color crimsonDark = Color(0xFF9F1239);

  static const Color textLight = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFFCBD5E1);
  static const Color borderSubtle = Color(0x26D0D7E2);
  static const Color successGreen = Color(0xFF10B981);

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
      primary: beigeRaised,
      onPrimary: inkText,
      secondary: goldPrimary,
      onSecondary: inkText,
      error: crimsonRed,
      onError: Colors.white,
      surface: skyBackground,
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
        backgroundColor: MaterialStatePropertyAll(beigeRaised),
        foregroundColor: MaterialStatePropertyAll(inkText),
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
      backgroundColor: beigeRaised,
      foregroundColor: inkText,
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
      backgroundColor: beigeRaised,
      selectedItemColor: inkText,
      unselectedItemColor: royalNavyMid,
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
