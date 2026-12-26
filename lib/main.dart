library dughry;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geocoding/geocoding.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:url_launcher/url_launcher.dart';
// ignore: deprecated_member_use
import 'package:flutter_localizations/flutter_localizations.dart';

part 'core/theme.dart';
part 'core/location.dart';
part 'app/shell.dart';
part 'features/accounts.dart';
part 'features/customer_cloud.dart';
part 'features/catalog.dart';
part 'features/dashboard.dart';
part 'features/homepage_ads_admin.dart';
part 'features/location_picker.dart';
part 'features/marketplace.dart';
part 'features/notifications.dart';
part 'features/notification_bell.dart';
part 'features/finance.dart';
part 'features/commission.dart';
part 'features/clothing_admin.dart';
part 'features/electrical_appliances_admin.dart';
part 'features/spare_parts_admin.dart';
part 'features/home_tools_admin.dart';
part 'features/provider_profile.dart';
part 'features/professional_departments_admin.dart';
part 'features/transport_registration.dart';
part 'features/transport_service.dart';
part 'features/transport_navigation.dart';
part 'features/transport_booking.dart';
part 'features/transport_finance.dart';

const String dughrySupabaseUrl = 'https://spgeybmfbxoswauxlboa.supabase.co';
const String dughrySupabasePublishableKey = 'sb_publishable_JBVAV8tbezkqc29KwU-RMw_JiQfrZzT';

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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: dughrySupabaseUrl,
    publishableKey: dughrySupabasePublishableKey,
  );
  await DughryAdminSessionStore.restore();
  await DughryCustomerAuthStore.restoreSession();
  await DughryLocationStore.restore();
  await DughryAppStateStore.restoreCommerceState();
  await DughryPortalStore.restoreRecords();
  await DughryMarketplaceStore.restore();
  await DughryAppStateStore.restoreCategoryVisibility();
  await DughryAppStateStore.restoreCategories();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: DughryColors.royalNavyDeep,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: DughryColors.royalNavyDeep,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const DughryApp());
}
