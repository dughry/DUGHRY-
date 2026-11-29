part of dughry;

class _GovernorateGpsSheet extends StatefulWidget {
  final VoidCallback onLocationChanged;

  const _GovernorateGpsSheet({required this.onLocationChanged});

  @override
  State<_GovernorateGpsSheet> createState() => _GovernorateGpsSheetState();
}

class _GovernorateGpsSheetState extends State<_GovernorateGpsSheet> {
  late String _tempGovId;
  late String _tempCenter;
  bool _gpsBusy = false;
  LatLng? _pickedPoint;

  Future<void> _setPoint(double lat, double lng) async {
    DughryLocationStore.currentLatitude = lat;
    DughryLocationStore.currentLongitude = lng;
    _pickedPoint = LatLng(lat, lng);
    try {
      final marks = await placemarkFromCoordinates(lat, lng);
      if (marks.isNotEmpty) {
        final mark = marks.first;
        DughryLocationStore.currentAddress = [mark.street, mark.subLocality, mark.locality, mark.administrativeArea].where((v) => v != null && v.trim().isNotEmpty).join('، ');
      }
    } catch (_) {
      DughryLocationStore.currentAddress = 'إحداثيات الموقع: ${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
    }
    if (mounted) setState(() {});
  }

  Future<void> _detectGps() async {
    setState(() => _gpsBusy = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('شغّل خدمة الموقع GPS من إعدادات الهاتف أولاً.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception('إذن تحديد الموقع غير متاح. يمكنك اختيار المحافظة يدويًا.');
      }
      final position = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)));
      await _setPoint(position.latitude, position.longitude);
      final nearest = DughryLocationStore.governorates.reduce((a, b) {
        final da = math.pow(a.lat - position.latitude, 2) + math.pow(a.lng - position.longitude, 2);
        final db = math.pow(b.lat - position.latitude, 2) + math.pow(b.lng - position.longitude, 2);
        return da <= db ? a : b;
      });
      setState(() {
        _tempGovId = nearest.id;
        _tempCenter = nearest.availableCenters.isNotEmpty ? nearest.availableCenters.first : 'يُحدد يدويًا';
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديد إحداثيات موقعك. راجع المحافظة والمنطقة ثم احفظ.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _gpsBusy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _tempGovId = DughryLocationStore.selectedGovernorateId;
    _tempCenter = DughryLocationStore.selectedCenter;
    if (DughryLocationStore.currentLatitude != null && DughryLocationStore.currentLongitude != null) {
      _pickedPoint = LatLng(DughryLocationStore.currentLatitude!, DughryLocationStore.currentLongitude!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gov = DughryLocationStore.governorates.firstWhere(
      (g) => g.id == _tempGovId,
      orElse: () => DughryLocationStore.governorates[2],
    );

    final centers = DughryLocationStore.majorCities[_tempGovId] ?? gov.availableCenters;
    final mapCenter = _pickedPoint ?? LatLng(gov.lat, gov.lng);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
             'اختيار المحافظة والمركز',
              style: TextStyle(
                color: DughryColors.silverBright,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _gpsBusy ? null : _detectGps,
              icon: _gpsBusy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.my_location_rounded),
              label: Text(_gpsBusy ? 'جارٍ تحديد الموقع...' : 'تحديد موقعي الحالي GPS'),
              style: OutlinedButton.styleFrom(foregroundColor: DughryColors.goldBright, side: const BorderSide(color: DughryColors.goldPrimary)),
            ),
            const SizedBox(height: 10),
            Container(
              height: 185,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: DughryColors.silverPrimary)),
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: mapCenter,
                  initialZoom: 12,
                  onTap: (_, point) => _setPoint(point.latitude, point.longitude),
                ),
                children: [
                  TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.dughry.dughry.preview'),
                  MarkerLayer(markers: [Marker(point: mapCenter, width: 44, height: 44, child: const Icon(Icons.location_pin, color: Colors.red, size: 42))]),
                  Align(alignment: Alignment.bottomLeft, child: Container(margin: const EdgeInsets.all(5), padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), color: Colors.white.withValues(alpha: .85), child: const Text('© OpenStreetMap contributors', style: TextStyle(color: Colors.black, fontSize: 8)))),
                ],
              ),
            ),
            const SizedBox(height: 5),
            const Text('المس الخريطة لتثبيت نقطة التسليم أو تعديلها.', style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
            if (DughryLocationStore.currentAddress.isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text('العنوان التقريبي: ${DughryLocationStore.currentAddress}', style: const TextStyle(color: DughryColors.silverBright, fontSize: 11))),
            const SizedBox(height: 12),
            const Text(
              'كل محافظات مصر',
              style: TextStyle(color: DughryColors.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 230,
              child: GridView.builder(
                itemCount: DughryLocationStore.governorates.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 7,
                  mainAxisSpacing: 7,
                  childAspectRatio: 1.8,
                ),
                itemBuilder: (context, index) {
                  final item = DughryLocationStore.governorates[index];
                  final selected = item.id == _tempGovId;
                  final label = item.id == 'minya'
                      ? '${item.nameAr} (جزئي)'
                      : item.isAvailable
                          ? item.nameAr
                          : '${item.nameAr} (قريباً)';
                  return ChoiceChip(
                    label: Text(label, textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 10)),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        _tempGovId = item.id;
                        final cities = DughryLocationStore.majorCities[item.id] ?? item.availableCenters;
                        _tempCenter = cities.isNotEmpty ? cities.first : 'قريباً';
                      });
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            if (centers.isNotEmpty)
              DropdownButtonFormField<String>(
                initialValue: centers.contains(_tempCenter)
                    ? _tempCenter
                    : centers.first,
                dropdownColor: DughryColors.royalNavyCard,
                decoration: const InputDecoration(
                  labelText: 'المركز أو المنطقة',
                  filled: true,
                  fillColor: DughryColors.royalNavyCard,
                ),
                items: centers
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _tempCenter = val);
                },
              )
            else
              Text(
                gov.comingSoonNote,
                style: const TextStyle(color: DughryColors.textSecondary),
              ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                if (DughryAppStateStore.cartItems.isNotEmpty &&
                    _tempGovId != DughryLocationStore.selectedGovernorateId) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('أتمم الطلب أو أفرغ السلة قبل تغيير المحافظة.'),
                    ),
                  );
                  return;
                }
                DughryLocationStore.selectedGovernorateId = _tempGovId;
                DughryLocationStore.selectedCenter = _tempCenter;
                DughryLocationStore.isGpsSynced = DughryLocationStore.currentLatitude != null && DughryLocationStore.currentLongitude != null;
                DughryLocationStore.persist();
                widget.onLocationChanged();
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: DughryColors.goldPrimary,
                foregroundColor: DughryColors.royalNavyDeep,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: const Text(
                'حفظ الموقع',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String badgeText;
  final Color badgeColor;

  const _NotificationTile({
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        title,
        style: const TextStyle(
          color: DughryColors.textLight,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          color: DughryColors.textSecondary,
          fontSize: 12,
        ),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: badgeColor.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: badgeColor),
        ),
        child: Text(
          badgeText,
          style: TextStyle(
            color: badgeColor,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
