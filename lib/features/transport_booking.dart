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

class _TransportBookingTabViewState extends State<TransportBookingTabView> {
  final _pickupLabel = TextEditingController();
  final _destinationLabel = TextEditingController();
  final _fare = TextEditingController();
  LatLng? _pickup;
  LatLng? _destination;
  bool _choosingPickup = true;
  bool _loading = false;
  String? _error;
  List<TransportRideRecord> _rides = [];

  @override
  void initState() {
    super.initState();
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
  void dispose() {
    _pickupLabel.dispose();
    _destinationLabel.dispose();
    _fare.dispose();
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
      if (mounted) setState(() { _rides = rides; _loading = false; });
    } catch (error) {
      if (mounted) setState(() { _error = error.toString(); _loading = false; });
    }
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
          backgroundColor: DughryColors.royalNavyCard,
          title: const Text('عروض السائقين', style: TextStyle(color: DughryColors.goldBright)),
          content: SizedBox(
            width: double.maxFinite,
            child: offers.isEmpty
                ? const Text('لسه مفيش عروض. جرّب التحديث بعد شوية.', style: TextStyle(color: DughryColors.textLight))
                : ListView(
                    shrinkWrap: true,
                    children: offers.map((offer) => Card(
                      color: DughryColors.royalNavySurface,
                      child: ListTile(
                        title: Text('${offer.offeredFare.toStringAsFixed(0)} جنيه', style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.bold)),
                        subtitle: Text(offer.message.isEmpty ? 'السائق المعتمد • ${offer.status}' : offer.message, style: const TextStyle(color: DughryColors.textLight)),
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
                            : Text(offer.status, style: const TextStyle(color: DughryColors.textSecondary)),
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
        backgroundColor: DughryColors.royalNavyCard,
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
    setState(() => _loading = true);
    try {
      await DughryTransportStore.updateRideStatus(ride.id, next);
      await _refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تحديث حالة المشوار: ${_statusLabel(next)}')),
      );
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
        const Text('حدد الركوب والوجهة على الخريطة، ثم اقترح السعر المناسب.', style: TextStyle(color: DughryColors.textSecondary)),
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
    if (_error != null) return Text('تعذر تحميل المشاوير: $_error', style: const TextStyle(color: DughryColors.textSecondary));
    if (_rides.isEmpty) return const Padding(
      padding: EdgeInsets.all(18),
      child: Text('لا توجد مشاوير حالياً.', textAlign: TextAlign.center, style: TextStyle(color: DughryColors.textSecondary)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _rides.map((ride) => Card(
        color: DughryColors.royalNavyCard,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${ride.pickupLabel}  ←  ${ride.destinationLabel}', style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.w800)),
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
              ] else ...[
                if (ride.agreedFare != null)
                  Text('السعر المتفق عليه: ${ride.agreedFare!.toStringAsFixed(0)} جنيه', style: const TextStyle(color: DughryColors.goldBright)),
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
            Text('الطلبات المفتوحة في ${DughryLocationStore.currentGovernorate.nameAr}', style: const TextStyle(color: DughryColors.textSecondary)),
          ],
          const SizedBox(height: 8),
          _buildRides(),
        ],
      ),
    );
  }
}
