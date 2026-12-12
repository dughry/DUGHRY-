part of dughry;

class TransportBookingTabView extends StatefulWidget {
  final bool driverMode;
  final VoidCallback onClear;

  const TransportBookingTabView({
    super.key,
    required this.driverMode,
    required this.onClear,
  });

  @override
  State<TransportBookingTabView> createState() => _TransportBookingTabViewState();
}

class _TransportBookingTabViewState extends State<TransportBookingTabView>
    with WidgetsBindingObserver {
  final _pickupLabel = TextEditingController();
  final _destinationLabel = TextEditingController();
  final _fare = TextEditingController();
  LatLng? _pickup;
  LatLng? _destination;
  bool _choosingPickup = true;
  bool _loading = false;
  String? _error;
  List<TransportRideRecord> _rides = [];
  StreamSubscription<Position>? _driverPositionSubscription;
  Timer? _passengerLocationTimer;
  Timer? _driverRideCheckTimer;
  final Map<String, TransportDriverLocationRecord> _driverLocations = {};
  LatLng? _driverCurrentPosition;
  final Map<String, DughryNavigationRoute> _navigationRoutes = {};
  final Set<String> _navigationRequests = {};
  final Map<String, LatLng> _lastNavigationOrigins = {};
  final Map<String, DateTime> _lastNavigationTimes = {};
  final Map<String, String> _navigationErrors = {};
  bool _locationNoticeShown = false;

  static const Set<String> _activeRideStatuses = {
    'driver_selected',
    'driver_arriving',
    'driver_arrived',
    'in_progress',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lat = DughryLocationStore.currentLatitude;
    final lng = DughryLocationStore.currentLongitude;
    final gov = DughryLocationStore.currentGovernorate;
    _pickup = lat != null && lng != null ? LatLng(lat, lng) : LatLng(gov.lat, gov.lng);
    _pickupLabel.text = DughryLocationStore.currentAddress.isNotEmpty
        ? DughryLocationStore.currentAddress
        : '${gov.nameAr} - ${DughryLocationStore.selectedCenter}';
    _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncLocationTracking(_rides));
    } else {
      _passengerLocationTimer?.cancel();
      _passengerLocationTimer = null;
      _driverRideCheckTimer?.cancel();
      _driverRideCheckTimer = null;
      unawaited(_stopDriverLocationTracking());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pickupLabel.dispose();
    _destinationLabel.dispose();
    _fare.dispose();
    _passengerLocationTimer?.cancel();
    _driverRideCheckTimer?.cancel();
    unawaited(_driverPositionSubscription?.cancel());
    super.dispose();
  }

  Future<void> _refresh() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final gov = DughryLocationStore.currentGovernorate.nameAr;
      final rides = widget.driverMode
          ? <TransportRideRecord>[
              ...await DughryTransportStore.loadOpenRidesForDriver(governorateAr: gov),
              ...await DughryTransportStore.loadAssignedRidesForDriver(),
            ]
          : await DughryTransportStore.loadMyRides();
      if (mounted) {
        setState(() { _rides = rides; _loading = false; });
        for (final ride in rides) {
          if (_navigationTarget(ride) == null) {
            _navigationRoutes.remove(ride.id);
            _navigationErrors.remove(ride.id);
            _lastNavigationOrigins.remove(ride.id);
            _lastNavigationTimes.remove(ride.id);
          }
        }
        if (widget.driverMode && _driverCurrentPosition != null) {
          for (final ride in rides) {
            final target = _navigationTarget(ride);
            if (target != null) {
              unawaited(_refreshNavigationRoute(ride, _driverCurrentPosition!, target));
            }
          }
        }
        unawaited(_syncLocationTracking(rides));
      }
    } catch (error) {
      if (mounted) setState(() { _error = error.toString(); _loading = false; });
    }
  }

  Future<void> _syncLocationTracking(List<TransportRideRecord> rides) async {
    final hasActiveAssignedRide = rides.any((ride) =>
        ride.assignedDriverProviderId != null &&
        _activeRideStatuses.contains(ride.status));

    if (widget.driverMode && hasActiveAssignedRide) {
      await _startDriverLocationTracking();
      _driverRideCheckTimer ??= Timer.periodic(
        const Duration(seconds: 15),
        (_) => unawaited(_checkDriverRideStillActive()),
      );
      _passengerLocationTimer?.cancel();
      _passengerLocationTimer = null;
      return;
    }

    _driverRideCheckTimer?.cancel();
    _driverRideCheckTimer = null;
    await _stopDriverLocationTracking();

    if (!widget.driverMode && hasActiveAssignedRide) {
      await _refreshPassengerLocations(rides);
      _passengerLocationTimer ??= Timer.periodic(
        const Duration(seconds: 12),
        (_) => unawaited(_refreshPassengerLocations(_rides)),
      );
    } else {
      _passengerLocationTimer?.cancel();
      _passengerLocationTimer = null;
      if (_driverLocations.isNotEmpty && mounted) {
        setState(_driverLocations.clear);
      }
    }
  }

  Future<void> _checkDriverRideStillActive() async {
    try {
      final active = await DughryTransportStore.loadAssignedRidesForDriver();
      if (active.isEmpty) {
        _driverRideCheckTimer?.cancel();
        _driverRideCheckTimer = null;
        await _stopDriverLocationTracking();
      }
    } catch (_) {
      // A temporary network issue does not change the active-ride state.
    }
  }

  Future<void> _startDriverLocationTracking() async {
    if (_driverPositionSubscription != null) return;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showLocationNotice('فعّل خدمة الموقع على الهاتف لمشاركة موقعك أثناء المشوار.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showLocationNotice('اسمح لدوجري باستخدام الموقع أثناء استعمال التطبيق لتحديث موقعك للعميل.');
        return;
      }
      if (!mounted ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      // Location sharing runs only while this active-ride screen is open.
      // No background tracking is started.
      try {
        final initialPosition = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
        );
        unawaited(_sendDriverLocation(initialPosition));
      } catch (_) {
        // The location stream below can still provide the first usable fix.
      }

      _driverPositionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 15,
        ),
      ).listen(
        (position) => unawaited(_sendDriverLocation(position)),
        onError: (_) => _showLocationNotice('تعذر قراءة موقع الهاتف. تحقق من إعدادات الموقع.'),
      );
    } catch (_) {
      _showLocationNotice('تعذر تشغيل مشاركة الموقع لهذا المشوار.');
    }
  }

  Future<void> _sendDriverLocation(Position position) async {
    final point = LatLng(position.latitude, position.longitude);
    if (mounted) setState(() => _driverCurrentPosition = point);
    for (final ride in _rides) {
      final target = _navigationTarget(ride);
      if (ride.assignedDriverProviderId != null && target != null) {
        unawaited(_refreshNavigationRoute(ride, point, target));
      }
    }
    try {
      await DughryTransportStore.updateDriverLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        heading: position.heading.isFinite ? position.heading : null,
        accuracyMeters: position.accuracy.isFinite && position.accuracy >= 0
            ? position.accuracy
            : null,
      );
    } catch (_) {
      _showLocationNotice('تعذر إرسال موقعك الآن. سنحاول مرة أخرى عند تحديث الموقع.');
    }
  }

  Future<void> _stopDriverLocationTracking() async {
    final subscription = _driverPositionSubscription;
    _driverPositionSubscription = null;
    await subscription?.cancel();
  }

  Future<void> _refreshPassengerLocations(
    List<TransportRideRecord> rides,
  ) async {
    if (widget.driverMode || !mounted) return;
    final activeRides = rides.where((ride) =>
        ride.assignedDriverProviderId != null &&
        _activeRideStatuses.contains(ride.status));
    final latest = <String, TransportDriverLocationRecord>{};
    for (final ride in activeRides) {
      try {
        final location =
            await DughryTransportStore.loadDriverLocationForRide(ride.id);
        if (location != null) latest[ride.id] = location;
      } catch (_) {
        // The ride screen remains usable if live location is temporarily unavailable.
      }
    }
    if (mounted) {
      setState(() {
        _driverLocations
          ..clear()
          ..addAll(latest);
      });
      for (final ride in activeRides) {
        final location = latest[ride.id];
        final target = _navigationTarget(ride);
        if (location != null && target != null) {
          unawaited(_refreshNavigationRoute(
            ride,
            LatLng(location.latitude, location.longitude),
            target,
          ));
        } else if (target == null) {
          _navigationRoutes.remove(ride.id);
        }
      }
    }
  }

  LatLng? _navigationTarget(TransportRideRecord ride) {
    if (ride.status == 'driver_selected' || ride.status == 'driver_arriving') {
      return LatLng(ride.pickupLatitude, ride.pickupLongitude);
    }
    if (ride.status == 'in_progress') {
      return LatLng(ride.destinationLatitude, ride.destinationLongitude);
    }
    return null;
  }

  bool _supportsNavigation(TransportRideRecord ride) {
    final governorate = ride.governorateAr.trim();
    return governorate.contains('القاهرة') || governorate.contains('الجيزة');
  }

  Future<void> _refreshNavigationRoute(
    TransportRideRecord ride,
    LatLng origin,
    LatLng target,
  ) async {
    if (!_supportsNavigation(ride)) {
      const message = 'الملاحة متاحة حاليًا في القاهرة والجيزة فقط.';
      if (_navigationErrors[ride.id] != message && mounted) {
        _navigationRoutes.remove(ride.id);
        _navigationErrors[ride.id] = message;
        setState(() {});
      }
      return;
    }
    if (_navigationRequests.contains(ride.id)) return;

    final previousOrigin = _lastNavigationOrigins[ride.id];
    final lastUpdate = _lastNavigationTimes[ride.id];
    final movedMeters = previousOrigin == null
        ? double.infinity
        : Geolocator.distanceBetween(
            previousOrigin.latitude,
            previousOrigin.longitude,
            origin.latitude,
            origin.longitude,
          );
    final refreshDue = lastUpdate == null ||
        DateTime.now().difference(lastUpdate) >= const Duration(seconds: 45);
    if (previousOrigin != null && movedMeters < 80 && !refreshDue) return;

    _navigationRequests.add(ride.id);
    if (mounted) setState(() => _navigationErrors.remove(ride.id));
    try {
      final route = await DughryNavigationService.route(start: origin, end: target);
      if (!mounted) return;
      _navigationRoutes[ride.id] = route;
      _lastNavigationOrigins[ride.id] = origin;
      _lastNavigationTimes[ride.id] = DateTime.now();
      _navigationErrors.remove(ride.id);
    } catch (error) {
      if (mounted) _navigationErrors[ride.id] = error.toString();
    } finally {
      _navigationRequests.remove(ride.id);
      if (mounted) setState(() {});
    }
  }

  Widget _buildMapAttribution() => RichAttributionWidget(
        attributions: [
          TextSourceAttribution(
            '© OpenStreetMap contributors',
            onTap: () => unawaited(
              launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),
            ),
          ),
        ],
      );

  String _navigationEtaLabel(DughryNavigationRoute route) {
    final minutes = route.duration.inMinutes;
    if (minutes < 1) return 'أقل من دقيقة';
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    if (hours > 0) return '$hours ساعة و$remainingMinutes دقيقة';
    return '$minutes دقيقة';
  }

  Widget _buildDriverNavigation(TransportRideRecord ride) {
    final current = _driverCurrentPosition;
    if (current == null) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'جارٍ تحديد موقع السائق لعرض مسار الطريق...',
          style: TextStyle(color: DughryColors.inkText, fontSize: 12),
        ),
      );
    }

    final target = _navigationTarget(ride) ??
        LatLng(ride.pickupLatitude, ride.pickupLongitude);
    final route = _navigationRoutes[ride.id];
    final center = LatLng(
      (current.latitude + target.latitude) / 2,
      (current.longitude + target.longitude) / 2,
    );
    final heading = ride.status == 'in_progress'
        ? 'المسار إلى وجهة العميل'
        : 'مسار الوصول إلى العميل';

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            heading,
            style: const TextStyle(
              color: DughryColors.goldBright,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          if (route != null)
            Text(
              'المسافة ${route.distanceKm.toStringAsFixed(1)} كم • زمن الوصول ${_navigationEtaLabel(route)}',
              style: const TextStyle(color: DughryColors.inkText, fontSize: 12),
            )
          else if (ride.status == 'driver_arrived')
            const Text(
              'وصلت للعميل. بعد بدء الرحلة سيظهر مسار الطريق إلى الوجهة.',
              style: TextStyle(color: DughryColors.inkText, fontSize: 12),
            )
          else if (_navigationRequests.contains(ride.id))
            const Text(
              'جارٍ حساب الطريق الفعلي...',
              style: TextStyle(color: DughryColors.inkText, fontSize: 12),
            )
          else if (_navigationErrors[ride.id] != null)
            Text(
              'تعذر حساب المسار: ${_navigationErrors[ride.id]}',
              style: const TextStyle(color: DughryColors.inkText, fontSize: 11),
            ),
          const SizedBox(height: 6),
          SizedBox(
            height: 180,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: FlutterMap(
                key: ValueKey(
                  'driver-navigation-${ride.id}-${route?.duration.inSeconds ?? 0}-${current.latitude.toStringAsFixed(4)}',
                ),
                options: MapOptions(initialCenter: center, initialZoom: 12.5),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.dughry.dughry.preview',
                  ),
                  if (route != null)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: route.points,
                          color: DughryColors.goldBright,
                          strokeWidth: 5,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: current,
                        width: 42,
                        height: 42,
                        child: const Icon(
                          Icons.local_taxi_rounded,
                          color: Colors.amber,
                          size: 36,
                        ),
                      ),
                      Marker(
                        point: target,
                        width: 36,
                        height: 40,
                        child: Icon(
                          ride.status == 'in_progress'
                              ? Icons.flag_rounded
                              : Icons.person_pin_circle_rounded,
                          color: DughryColors.goldBright,
                          size: 34,
                        ),
                      ),
                    ],
                  ),
                  _buildMapAttribution(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showLocationNotice(String message) {
    if (!mounted || _locationNoticeShown) return;
    _locationNoticeShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    });
  }

  Widget _buildDriverLocation(TransportRideRecord ride) {
    final location = _driverLocations[ride.id];
    if (location == null) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'جارٍ انتظار تحديث موقع السائق...',
          style: TextStyle(color: DughryColors.inkText, fontSize: 12),
        ),
      );
    }
    final point = LatLng(location.latitude, location.longitude);
    final target = _navigationTarget(ride);
    final route = _navigationRoutes[ride.id];
    final updated = location.updatedAt.toLocal();
    final time =
        '${updated.hour.toString().padLeft(2, '0')}:${updated.minute.toString().padLeft(2, '0')}';
    final center = target == null
        ? point
        : LatLng(
            (point.latitude + target.latitude) / 2,
            (point.longitude + target.longitude) / 2,
          );
    final routeLabel = ride.status == 'in_progress'
        ? 'مسار السائق إلى وجهتك'
        : ride.status == 'driver_arrived'
            ? 'السائق وصل إلى نقطة الركوب'
            : 'مسار السائق إليك';

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'موقع السائق المباشر • آخر تحديث $time',
            style: const TextStyle(
              color: DughryColors.goldBright,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          Text(
            routeLabel,
            style: const TextStyle(color: DughryColors.inkText, fontSize: 12),
          ),
          if (route != null)
            Text(
              'المسافة ${route.distanceKm.toStringAsFixed(1)} كم • زمن الوصول ${_navigationEtaLabel(route)}',
              style: const TextStyle(color: DughryColors.inkText, fontSize: 12),
            )
          else if (_navigationRequests.contains(ride.id))
            const Text(
              'جارٍ حساب الطريق الفعلي...',
              style: TextStyle(color: DughryColors.inkText, fontSize: 12),
            )
          else if (_navigationErrors[ride.id] != null)
            Text(
              'تعذر حساب المسار: ${_navigationErrors[ride.id]}',
              style: const TextStyle(color: DughryColors.inkText, fontSize: 11),
            ),
          const SizedBox(height: 6),
          SizedBox(
            height: 180,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: FlutterMap(
                key: ValueKey(
                  'driver-location-${ride.id}-${location.updatedAt.millisecondsSinceEpoch}-${route?.duration.inSeconds ?? 0}',
                ),
                options: MapOptions(initialCenter: center, initialZoom: 12.5),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.dughry.dughry.preview',
                  ),
                  if (route != null)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: route.points,
                          color: DughryColors.goldBright,
                          strokeWidth: 5,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: point,
                        width: 42,
                        height: 42,
                        child: const Icon(
                          Icons.local_taxi_rounded,
                          color: Colors.amber,
                          size: 36,
                        ),
                      ),
                      if (target != null)
                        Marker(
                          point: target,
                          width: 36,
                          height: 40,
                          child: Icon(
                            ride.status == 'in_progress'
                                ? Icons.flag_rounded
                                : Icons.person_pin_circle_rounded,
                            color: DughryColors.goldBright,
                            size: 34,
                          ),
                        ),
                    ],
                  ),
                  _buildMapAttribution(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _setMapPoint(LatLng point) async {
    try {
      final marks = await placemarkFromCoordinates(point.latitude, point.longitude);
      final mark = marks.isEmpty ? null : marks.first;
      final label = mark == null
          ? '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}'
          : [mark.street, mark.subLocality, mark.locality, mark.administrativeArea]
              .where((value) => value != null && value.trim().isNotEmpty)
              .join('، ');
      if (!mounted) return;
      setState(() {
        if (_choosingPickup) {
          _pickup = point;
          _pickupLabel.text = label;
        } else {
          _destination = point;
          _destinationLabel.text = label;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (_choosingPickup) {
          _pickup = point;
          _pickupLabel.text = '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';
        } else {
          _destination = point;
          _destinationLabel.text = '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';
        }
      });
    }
  }

  Future<void> _createRide() async {
    final pickup = _pickup;
    final destination = _destination;
    final fare = double.tryParse(_fare.text.trim());
    if (pickup == null || destination == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('حدد نقطة الركوب والوجهة من الخريطة أولاً.')),
      );
      return;
    }
    if (_pickupLabel.text.trim().isEmpty || _destinationLabel.text.trim().isEmpty || fare == null || fare <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اكتب عنوان الركوب والوجهة وسعراً صحيحاً.')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      await DughryTransportStore.createRide(
        pickupLabel: _pickupLabel.text,
        pickupLatitude: pickup.latitude,
        pickupLongitude: pickup.longitude,
        destinationLabel: _destinationLabel.text,
        destinationLatitude: destination.latitude,
        destinationLongitude: destination.longitude,
        governorateAr: DughryLocationStore.currentGovernorate.nameAr,
        proposedFare: fare,
      );
      _fare.clear();
      _destination = null;
      _destinationLabel.clear();
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إرسال طلب المشوار للسائقين المعتمدين في محافظتك.')),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر إرسال الطلب: ${error.toString().replaceFirst('Exception: ', '')}')),
        );
      }
    }
  }

  Future<void> _showOffers(TransportRideRecord ride) async {
    try {
      final offers = await DughryTransportStore.loadOffersForRide(ride.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: const Text('عروض السائقين', style: TextStyle(color: DughryColors.goldBright)),
          content: SizedBox(
            width: double.maxFinite,
            child: offers.isEmpty
                ? const Text('لسه مفيش عروض. جرّب التحديث بعد شوية.', style: TextStyle(color: DughryColors.inkText))
                : ListView(
                    shrinkWrap: true,
                    children: offers.map((offer) => Card(
                      color: DughryColors.beigeRaised,
                      child: ListTile(
                        title: Text('${offer.offeredFare.toStringAsFixed(0)} جنيه', style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.bold)),
                        subtitle: Text(offer.message.isEmpty ? 'السائق المعتمد • ${offer.status}' : offer.message, style: const TextStyle(color: DughryColors.inkText)),
                        trailing: offer.status == 'pending' || offer.status == 'countered'
                            ? FilledButton(
                                onPressed: () async {
                                  try {
                                    await DughryTransportStore.selectOffer(offer.id);
                                    if (dialogContext.mounted) Navigator.pop(dialogContext);
                                    await _refresh();
                                  } catch (error) {
                                    if (dialogContext.mounted) {
                                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                                        SnackBar(content: Text('تعذر اختيار العرض: $error')),
                                      );
                                    }
                                  }
                                },
                                child: const Text('اختيار'),
                              )
                            : Text(offer.status, style: const TextStyle(color: DughryColors.inkText)),
                      ),
                    )).toList(),
                  ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق'))],
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحميل العروض: $error')));
    }
  }

  Future<void> _makeOffer(TransportRideRecord ride) async {
    final controller = TextEditingController(text: ride.proposedFare.toStringAsFixed(0));
    final messageController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('تقديم عرض للمشوار', style: TextStyle(color: DughryColors.goldBright)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'السعر بالجنيه'),
            ),
            TextField(
              controller: messageController,
              decoration: const InputDecoration(labelText: 'رسالة للعميل (اختياري)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('إرسال العرض'),
          ),
        ],
      ),
    );
    final amount = double.tryParse(controller.text.trim());
    controller.dispose();
    final message = messageController.text.trim();
    messageController.dispose();
    if (result != true || amount == null || amount <= 0) return;
    try {
      await DughryTransportStore.submitOffer(rideId: ride.id, offeredFare: amount, message: message);
      await _refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إرسال عرضك للعميل.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إرسال العرض: $error')));
    }
  }

  Future<void> _advanceRide(TransportRideRecord ride) async {
    final next = switch (ride.status) {
      'driver_selected' => 'driver_arriving',
      'driver_arriving' => 'driver_arrived',
      'driver_arrived' => 'in_progress',
      'in_progress' => 'completed',
      _ => null,
    };
    if (next == null) return;

    double? collectedFare;
    if (next == 'completed') {
      final controller = TextEditingController(
        text: (ride.agreedFare ?? ride.proposedFare).toStringAsFixed(2),
      );
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: const Text(
            'إنهاء المشوار وتسجيل الأجرة',
            style: TextStyle(color: DughryColors.goldBright),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'اكتب المبلغ الذي استلمته فعليًا من العميل. ستُحسب عمولة دوجري على هذا المبلغ فقط.',
                style: TextStyle(color: DughryColors.inkText),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'الأجرة المحصّلة فعليًا بالجنيه',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('رجوع'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('تأكيد إنهاء المشوار'),
            ),
          ],
        ),
      );
      final entered = controller.text.trim();
      controller.dispose();
      if (confirmed != true) return;
      collectedFare = double.tryParse(entered);
      if (collectedFare == null || collectedFare! <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('أدخل أجرة محصّلة صحيحة أكبر من صفر.')),
          );
        }
        return;
      }
    }

    setState(() => _loading = true);
    try {
      if (next == 'completed') {
        await DughryTransportStore.completeRide(
          ride.id,
          fareCollected: collectedFare!,
        );
      } else {
        await DughryTransportStore.updateRideStatus(ride.id, next);
      }
      if (next == 'completed') {
        _driverRideCheckTimer?.cancel();
        _driverRideCheckTimer = null;
        await _stopDriverLocationTracking();
      }
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم تحديث حالة المشوار: ${_statusLabel(next)}')),
        );
      }
    } catch (error) {
      if (mounted) setState(() { _loading = false; _error = error.toString(); });
    }
  }

  String _driverActionLabel(String status) => switch (status) {
    'driver_selected' => 'ابدأ التحرك للعميل',
    'driver_arriving' => 'وصلت إلى العميل',
    'driver_arrived' => 'ابدأ الرحلة',
    'in_progress' => 'إنهاء الرحلة',
    _ => '',
  };
  String _statusLabel(String status) => switch (status) {
    'searching' => 'بانتظار عروض السائقين',
    'driver_selected' => 'تم اختيار السائق',
    'driver_arriving' => 'السائق في الطريق إليك',
    'driver_arrived' => 'السائق وصل',
    'in_progress' => 'المشوار بدأ',
    'completed' => 'المشوار انتهى',
    'cancelled' => 'المشوار ملغي',
    'expired' => 'انتهت صلاحية الطلب',
    _ => status,
  };

  Widget _buildCustomerForm() {
    final center = _pickup ?? LatLng(
      DughryLocationStore.currentGovernorate.lat,
      DughryLocationStore.currentGovernorate.lng,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('احجز مشوارك', style: TextStyle(color: DughryColors.goldBright, fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        const Text('حدد الركوب والوجهة على الخريطة، ثم اقترح السعر المناسب.', style: TextStyle(color: DughryColors.inkText)),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('تحديد الركوب'), icon: Icon(Icons.trip_origin)),
            ButtonSegment(value: false, label: Text('تحديد الوجهة'), icon: Icon(Icons.place)),
          ],
          selected: {_choosingPickup},
          onSelectionChanged: (values) => setState(() => _choosingPickup = values.first),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 230,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: FlutterMap(
              options: MapOptions(
                initialCenter: center,
                initialZoom: 12,
                onTap: (_, point) => _setMapPoint(point),
              ),
              children: [
                TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.dughry.dughry.preview'),
                MarkerLayer(markers: [
                  if (_pickup != null) Marker(point: _pickup!, width: 34, height: 38, child: const Icon(Icons.trip_origin, color: Colors.green, size: 32)),
                  if (_destination != null) Marker(point: _destination!, width: 34, height: 38, child: const Icon(Icons.location_pin, color: Colors.red, size: 36)),
                ]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _pickupLabel,
          decoration: const InputDecoration(labelText: 'مكان الركوب', prefixIcon: Icon(Icons.trip_origin)),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _destinationLabel,
          decoration: const InputDecoration(labelText: 'الوجهة', prefixIcon: Icon(Icons.location_on)),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _fare,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'السعر المقترح بالجنيه', prefixIcon: Icon(Icons.payments_outlined)),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _loading ? null : _createRide,
          icon: const Icon(Icons.local_taxi_rounded),
          label: const Text('إرسال طلب المشوار'),
          style: FilledButton.styleFrom(backgroundColor: DughryColors.goldBright, foregroundColor: DughryColors.royalNavyDeep),
        ),
      ],
    );
  }

  Widget _buildRides() {
    if (_loading) return const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()));
    if (_error != null) return Text('تعذر تحميل المشاوير: $_error', style: const TextStyle(color: DughryColors.inkText));
    if (_rides.isEmpty) return const Padding(
      padding: EdgeInsets.all(18),
      child: Text('لا توجد مشاوير حالياً.', textAlign: TextAlign.center, style: TextStyle(color: DughryColors.inkText)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _rides.map((ride) => Card(
        color: DughryColors.beigeSurface,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${ride.pickupLabel}  ←  ${ride.destinationLabel}', style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text('السعر المقترح: ${ride.proposedFare.toStringAsFixed(0)} جنيه • ${_statusLabel(ride.status)}', style: const TextStyle(color: DughryColors.goldBright, fontSize: 12)),
              if (widget.driverMode) ...[
                if (ride.status == 'searching')
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton(
                      onPressed: () => _makeOffer(ride),
                      child: const Text('قدّم عرض سعر'),
                    ),
                  )
                else if (_driverActionLabel(ride.status).isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: _loading ? null : () => _advanceRide(ride),
                      icon: const Icon(Icons.navigation_rounded),
                      label: Text(_driverActionLabel(ride.status)),
                    ),
                  ),
                if (ride.assignedDriverProviderId != null &&
                    _activeRideStatuses.contains(ride.status))
                  _buildDriverNavigation(ride),
              ] else ...[
                if (ride.agreedFare != null)
                  Text('السعر المتفق عليه: ${ride.agreedFare!.toStringAsFixed(0)} جنيه', style: const TextStyle(color: DughryColors.goldBright)),
                if (ride.assignedDriverProviderId != null &&
                    _activeRideStatuses.contains(ride.status))
                  _buildDriverLocation(ride),
                Row(
                  children: [
                    TextButton(onPressed: () => _showOffers(ride), child: const Text('عروض السائقين')),
                    const Spacer(),
                    if (ride.status == 'searching' || ride.status == 'driver_selected')
                      TextButton(
                        onPressed: () async {
                          try {
                            await DughryTransportStore.cancelRide(ride.id);
                            await _refresh();
                          } catch (error) {
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إلغاء المشوار: $error')));
                          }
                        },
                        child: const Text('إلغاء'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      )).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              IconButton(onPressed: widget.onClear, icon: const Icon(Icons.arrow_forward_rounded, color: DughryColors.goldBright)),
              Expanded(
                child: Text(widget.driverMode ? 'طلبات المشاوير للسائق' : 'مواصلات دوجري',
                  style: const TextStyle(color: DughryColors.goldBright, fontSize: 20, fontWeight: FontWeight.w900)),
              ),
              IconButton(onPressed: _loading ? null : _refresh, icon: const Icon(Icons.refresh, color: DughryColors.goldBright)),
            ],
          ),
          if (!widget.driverMode) ...[
            _buildCustomerForm(),
            const Divider(color: DughryColors.goldMuted, height: 28),
            const Text('مشاويري', style: TextStyle(color: DughryColors.goldBright, fontSize: 16, fontWeight: FontWeight.w900)),
          ] else ...[
            Text('الطلبات المفتوحة في ${DughryLocationStore.currentGovernorate.nameAr}', style: const TextStyle(color: DughryColors.inkText)),
            const SizedBox(height:8),
            OutlinedButton.icon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (ctx) => Dialog(
                  backgroundColor: DughryColors.skyBackground,
                  insetPadding: const EdgeInsets.all(12),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(8),
                    child: const TransportDriverStatementPanel(),
                  ),
                ),
              ),
              icon: const Icon(Icons.receipt_long_rounded),
              label: const Text('كشف حسابي وتسوية مستحقات دوجري'),
            ),
            if (_rides.any((ride) =>
                ride.assignedDriverProviderId != null &&
                _activeRideStatuses.contains(ride.status)))
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'يتم مشاركة موقعك مع العميل أثناء المشوار النشط فقط، ويتوقف التتبع عند انتهاء المشوار.',
                  style: TextStyle(color: DughryColors.inkText, fontSize: 12),
                ),
              ),
          ],
          const SizedBox(height: 8),
          _buildRides(),
        ],
      ),
    );
  }
}
