part of dughry;

class DughryApp extends StatelessWidget {
  const DughryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'دوجري | DUGHRY',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: DughryColors.skyBackground,
        colorScheme: const ColorScheme.light(
          primary: DughryColors.royalNavyDeep,
          secondary: DughryColors.goldPrimary,
          error: DughryColors.crimsonRed,
          surface: Colors.white,
          onPrimary: Colors.white,
          onSurface: DughryColors.royalNavyDeep,
        ),
        fontFamily: 'Cairo',
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            color: DughryColors.royalNavyDeep,
            fontWeight: FontWeight.w800,
          ),
          titleLarge: TextStyle(
            color: DughryColors.royalNavyDeep,
            fontWeight: FontWeight.w700,
          ),
          bodyLarge: TextStyle(
            color: DughryColors.royalNavyDeep,
          ),
          bodyMedium: TextStyle(
            color: DughryColors.royalNavyMid,
          ),
        ),
      ),
      home: DughryNotificationDashboard(
        child: RoleDashboardScreen(
          initialRole: UserRoleType.customer,
          onLocationUpdated: () {},
        ),
      ),
    );
  }
}
