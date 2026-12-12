part of dughry;

class DughryNavigationRoute {
  final List<LatLng> points;
  final double distanceKm;
  final Duration duration;

  const DughryNavigationRoute({
    required this.points,
    required this.distanceKm,
    required this.duration,
  });
}

class DughryNavigationService {
  static const MethodChannel _channel = MethodChannel('com.dughry/navigation');
  static bool _ready = false;
  static Future<void>? _initializing;

  static Future<void> ensureReady() async {
    if (_ready) return;
    final pending = _initializing;
    if (pending != null) {
      await pending;
      return;
    }

    final future = _initialize();
    _initializing = future;
    try {
      await future;
    } finally {
      _initializing = null;
    }
  }

  static Future<void> _initialize() async {
    await _channel.invokeMethod<bool>('initialize');
    _ready = true;
  }

  static Future<DughryNavigationRoute> route({
    required LatLng start,
    required LatLng end,
  }) async {
    await ensureReady();
    final raw = await _channel.invokeMethod<String>('route', {
      'startLat': start.latitude,
      'startLon': start.longitude,
      'endLat': end.latitude,
      'endLon': end.longitude,
    });
    if (raw == null || raw.isEmpty) {
      throw StateError('محرك الملاحة لم يرجع بيانات للطريق.');
    }

    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('استجابة الملاحة غير مفهومة.');
    }
    final trip = decoded['trip'];
    if (trip is! Map) {
      final message = decoded['error']?.toString() ??
          decoded['status_message']?.toString() ??
          'لم يتم العثور على طريق مناسب بين النقطتين.';
      throw StateError(message);
    }

    final legs = trip['legs'];
    if (legs is! List || legs.isEmpty) {
      throw StateError('المحرك لم يجد مقاطع طريق صالحة.');
    }

    final points = <LatLng>[];
    for (final leg in legs) {
      if (leg is! Map) continue;
      final shape = leg['shape'];
      if (shape is! String || shape.isEmpty) continue;
      final decodedLeg = _decodePolyline6(shape);
      if (points.isNotEmpty && decodedLeg.isNotEmpty) {
        decodedLeg.removeAt(0);
      }
      points.addAll(decodedLeg);
    }
    if (points.length < 2) {
      throw StateError('تعذر قراءة خط الطريق من بيانات المحرك.');
    }

    final summary = trip['summary'];
    if (summary is! Map) {
      throw StateError('بيانات المسافة والوقت غير متاحة.');
    }
    final distance = summary['length'];
    final seconds = summary['time'];
    if (distance is! num || seconds is! num) {
      throw StateError('بيانات المسافة والوقت غير مكتملة.');
    }

    return DughryNavigationRoute(
      points: points,
      distanceKm: distance.toDouble(),
      duration: Duration(seconds: seconds.round()),
    );
  }

  static List<LatLng> _decodePolyline6(String encoded) {
    var index = 0;
    var latitude = 0;
    var longitude = 0;
    final points = <LatLng>[];

    int readDelta() {
      var result = 0;
      var shift = 0;
      var byte = 0;
      do {
        if (index >= encoded.length) {
          throw const FormatException('خط الطريق المشفر غير مكتمل.');
        }
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20);
      return (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
    }

    while (index < encoded.length) {
      latitude += readDelta();
      longitude += readDelta();
      points.add(LatLng(latitude / 1000000, longitude / 1000000));
    }
    return points;
  }
}
