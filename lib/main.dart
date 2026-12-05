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

  // Push is an optional service; it must never block the core app.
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
  } catch (error, stackTrace) {
    debugPrint('DUGHRY Firebase initialization skipped: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  // Supabase client construction is required by the app; initialization itself
  // is local SDK setup and is deliberately kept separate from remote restores.
  await Supabase.initialize(
    url: dughrySupabaseUrl,
    publishableKey: dughrySupabasePublishableKey,
  );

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
    await SystemChrome.setSystemUIOverlayStyle(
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

  // Register push only after the first frame. A notification plugin or device
  // permission issue must not be able to block or prevent the home screen.
  if (dughryFirebaseReady) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_dughryRestoreSafely(
        'Firebase push registration',
        DughryNotificationStore.initializePush,
      ));
    });
  }
}
