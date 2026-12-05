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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  await Supabase.initialize(
    url: dughrySupabaseUrl,
    publishableKey: dughrySupabasePublishableKey,
  );
  await DughryAdminSessionStore.restore();
  await DughryCustomerAuthStore.restoreSession();
  await DughryLocationStore.restore();
  await DughryAppStateStore.restoreCommerceState();
  await DughryPortalStore.restoreRecords();
  if (dughryFirebaseReady) {
    try {
      await DughryNotificationStore.initializePush();
    } catch (error) {
      debugPrint('DUGHRY push initialization skipped: $error');
    }
  }
  await DughryMarketplaceStore.restore();
  await DughryAppStateStore.restoreCategoryVisibility();
  await DughryAppStateStore.restoreCategories();
  if (DughryPortalStore.isAdminAuthenticated) {
    try {
      await DughryNotificationStore.startRealtime();
    } catch (_) {
      // Keep the app available if the in-app inbox is temporarily unreachable.
    }
  }
  SystemChrome.setPreferredOrientations([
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
  runApp(const DughryApp());
}
