library dughry;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geocoding/geocoding.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
// ignore: deprecated_member_use
import 'package:flutter_localizations/flutter_localizations.dart';

part 'core/theme.dart';
part 'core/location.dart';
part 'app/shell.dart';
part 'features/accounts.dart';
part 'features/customer_cloud.dart';
part 'features/catalog.dart';
part 'features/dashboard.dart';
part 'features/location_picker.dart';
part 'features/marketplace.dart';
part 'features/notifications.dart';
part 'features/finance.dart';
part 'features/commission.dart';
part 'features/provider_profile.dart';

const String dughrySupabaseUrl = 'https://spgeybmfbxoswauxlboa.supabase.co';
const String dughrySupabasePublishableKey = 'sb_publishable_JBVAV8tbezkqc29KwU-RMw_JiQfrZzT';

// Firebase push is optional: a Firebase configuration issue must never prevent app startup.
bool dughryFirebaseReady = false;

final SupabaseClient dughrySupabase = Supabase.instance.client;

// جلسة الإدارة مستقلة عن جلسة العميل/مقدم الخدمة.
final SupabaseClient dughryAdminSupabase = SupabaseClient(
  dughrySupabaseUrl,
  dughrySupabasePublishableKey,
  authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
);

SupabaseClient get dughryActiveAuthSupabase =>
    DughryPortalStore.isAdminAuthenticated
        ? dughryAdminSupabase
        : dughrySupabase;

@pragma('vm:entry-point')
Future<void> dughryFirebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'AIzaSyAqON6AzYm2sKEiWPkRY-ZtF-9WNooYUsw',
      appId: '1:955218941558:android:6cc27a2f9ae71fe78f7157',
      messagingSenderId: '955218941558',
      projectId: 'dughry-1c8f9',
      storageBucket: 'dughry-1c8f9.firebasestorage.app',
    ),
  );
}

// Each restore is isolated: a stale session, offline endpoint, or damaged
// local preference must not terminate the whole application before runApp.
Future<void> _dughryRestoreSafely(
  String step,
  Future<void> Function() restore,
) async {
  try {
    await restore().timeout(const Duration(seconds: 8));
  } catch (error, stackTrace) {
    debugPrint('DUGHRY startup step [$step] skipped: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Render a real Flutter screen immediately instead of leaving Android on a
  // blank launch window while local sessions and caches are restored.
  runApp(const DughryBootApp());

  // Supabase is required by the app, but a startup exception must be visible
  // and diagnosable instead of escaping main() and triggering Android's
  // repeated-crash / clear-app-data prompt.
  try {
    await Supabase.initialize(
      url: dughrySupabaseUrl,
      publishableKey: dughrySupabasePublishableKey,
    );
  } catch (error, stackTrace) {
    debugPrint('DUGHRY Supabase initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
    runApp(DughryStartupFailureApp(errorType: error.runtimeType.toString()));
    return;
  }

  await _dughryRestoreSafely('admin session', DughryAdminSessionStore.restore);
  await _dughryRestoreSafely('customer session/profile', DughryCustomerAuthStore.restoreSession);
  await _dughryRestoreSafely('saved location', DughryLocationStore.restore);
  await _dughryRestoreSafely('cart and local orders', DughryAppStateStore.restoreCommerceState);
  await _dughryRestoreSafely('registration records', DughryPortalStore.restoreRecords);

  await _dughryRestoreSafely('marketplace cache and server data', DughryMarketplaceStore.restore);
  await _dughryRestoreSafely('category visibility', DughryAppStateStore.restoreCategoryVisibility);
  await _dughryRestoreSafely('saved categories', DughryAppStateStore.restoreCategories);

  if (DughryPortalStore.isAdminAuthenticated) {
    await _dughryRestoreSafely('admin notification inbox', DughryNotificationStore.startRealtime);
  }

  try {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: DughryColors.royalNavyDeep,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  } catch (error) {
    debugPrint('DUGHRY system UI setup skipped: $error');
  }

  runApp(const DughryApp());

  // Firebase initialization and permission prompts are intentionally kept
  // outside the critical startup path. The home screen appears first.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_dughryInitializePushAfterFirstFrame());
  });
}

class DughryBootApp extends StatelessWidget {
  const DughryBootApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: DughryColors.royalNavyDeep,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'دوجري',
                style: TextStyle(
                  color: DughryColors.silverBright,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),
              const CircularProgressIndicator(color: DughryColors.silverBright),
              const SizedBox(height: 12),
              Text(
                'جارٍ تجهيز التطبيق...',
                style: TextStyle(color: DughryColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DughryStartupFailureApp extends StatelessWidget {
  final String errorType;

  const DughryStartupFailureApp({super.key, required this.errorType});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: DughryColors.royalNavyDeep,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: DughryColors.silverBright, size: 48),
                const SizedBox(height: 16),
                const Text(
                  'تعذر بدء دوجري',
                  style: TextStyle(
                    color: DughryColors.silverBright,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'حدث خطأ أثناء تهيئة التطبيق. بياناتك لم يتم مسحها. '
                  'لن نطلب منك حذف بيانات التطبيق لحل المشكلة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: DughryColors.textLight),
                ),
                const SizedBox(height: 12),
                Text(
                  'رمز التشخيص: $errorType',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: DughryColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _dughryInitializePushAfterFirstFrame() async {
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'AIzaSyAqON6AzYm2sKEiWPkRY-ZtF-9WNooYUsw',
        appId: '1:955218941558:android:6cc27a2f9ae71fe78f7157',
        messagingSenderId: '955218941558',
        projectId: 'dughry-1c8f9',
        storageBucket: 'dughry-1c8f9.firebasestorage.app',
      ),
    );
    FirebaseMessaging.onBackgroundMessage(dughryFirebaseBackgroundHandler);
    dughryFirebaseReady = true;
    await _dughryRestoreSafely(
      'Firebase push registration',
      DughryNotificationStore.initializePush,
    );
  } catch (error, stackTrace) {
    debugPrint('DUGHRY optional push startup skipped: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}
