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
import 'package:video_player/video_player.dart';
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

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]));
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: DughryColors.royalNavyDeep,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: DughryColors.royalNavyDeep,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  // Render a branded first frame immediately; initialize services behind it.
  runApp(const DughryStartupApp());
}

Future<void> _initializeDughryServices() async {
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
}

class DughryStartupApp extends StatefulWidget {
  const DughryStartupApp({super.key});

  @override
  State<DughryStartupApp> createState() => _DughryStartupAppState();
}

class _DughryStartupAppState extends State<DughryStartupApp> {
  VideoPlayerController? _startupVideo;
  bool _videoReady = false;
  bool _videoDone = false;
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    // Start app services and the local intro video at the same time.
    unawaited(_initialize());
    unawaited(_initializeStartupVideo());
  }

  Future<void> _initialize() async {
    try {
      await _initializeDughryServices();
      if (mounted) setState(() => _ready = true);
    } catch (error, stackTrace) {
      debugPrint('DUGHRY startup initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _initializeStartupVideo() async {
    final controller = VideoPlayerController.asset(
      'assets/videos/dughry_startup.mp4',
    );
    _startupVideo = controller;
    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      await controller.setLooping(false);
      await controller.setVolume(1.0);
      setState(() => _videoReady = true);
      controller.addListener(_handleStartupVideoProgress);
      await controller.play();
    } catch (error, stackTrace) {
      debugPrint('DUGHRY startup video unavailable: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) setState(() => _videoDone = true);
    }
  }

  void _handleStartupVideoProgress() {
    final controller = _startupVideo;
    if (controller == null || !controller.value.isInitialized) return;
    final value = controller.value;
    if (value.duration > Duration.zero &&
        value.position >= value.duration &&
        !value.isPlaying &&
        !_videoDone) {
      controller.removeListener(_handleStartupVideoProgress);
      setState(() => _videoDone = true);
    }
  }

  @override
  void dispose() {
    _startupVideo?.removeListener(_handleStartupVideoProgress);
    _startupVideo?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Do not enter the app until both the intro and service restoration finish.
    if (_ready && _videoDone) return const DughryApp();

    final controller = _startupVideo;
    final showVideo = _videoReady && !_videoDone && controller != null;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'EG'),
      theme: DughryColors.unifiedPageTheme,
      home: Scaffold(
        backgroundColor: showVideo
            ? Colors.black
            : DughryColors.royalNavyDeep,
        body: showVideo
            ? Center(
                child: SizedBox.expand(
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox(
                      width: controller.value.size.width,
                      height: controller.value.size.height,
                      child: VideoPlayer(controller),
                    ),
                  ),
                ),
              )
            : SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'DUGHRY',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            color: DughryColors.goldBright,
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'دوجري',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 25,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 28),
                        if (!_failed)
                          const CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(
                              DughryColors.goldBright,
                            ),
                          )
                        else
                          const Icon(
                            Icons.cloud_off_rounded,
                            color: DughryColors.goldBright,
                            size: 34,
                          ),
                        const SizedBox(height: 18),
                        Text(
                          _failed
                              ? 'تعذر تجهيز التطبيق. تحقق من اتصال الإنترنت وحاول فتحه مرة أخرى.'
                              : 'جاري تجهيز التطبيق...',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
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
}
