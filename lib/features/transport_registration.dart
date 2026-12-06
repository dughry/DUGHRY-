part of dughry;

class TransportRegistrationSection extends StatefulWidget {
  const TransportRegistrationSection({super.key});
  @override
  State<TransportRegistrationSection> createState() => _TransportRegistrationSectionState();
}

class _TransportRegistrationSectionState extends State<TransportRegistrationSection> {
  final _make = TextEditingController();
  final _model = TextEditingController();
  final _year = TextEditingController();
  final _color = TextEditingController();
  final _plate = TextEditingController();
  final _passengers = TextEditingController();
  final _cargo = TextEditingController();
  final _price = TextEditingController();
  final _areas = TextEditingController();
  final _availability = TextEditingController();
  final _driverExpiry = TextEditingController();
  final _vehicleExpiry = TextEditingController();
  final _vehicleType = TextEditingController();
  final _services = <String>{};
  final _picker = ImagePicker();
  File? _driverFront, _driverBack, _vehicleLicenseFront, _vehicleLicenseBack;
  File? _vehiclePhoto1, _vehiclePhoto2;
  bool _uploading = false;

  static const _serviceOptions = [
    'نقل ركاب ومشاوير خاصة', 'توصيل أفراد', 'نقل بضائع',
    'نقل أثاث', 'نقل بين المحافظات',
  ];
  static const _vehicleOptions = [
    'سيارة ملاكي', 'تاكسي', 'ميكروباص', 'أتوبيس',
    'نقل خفيف', 'نقل ثقيل', 'دراجة توصيل', 'أخرى',
  ];

  @override
  void dispose() {
    for (final c in [_make,_model,_year,_color,_plate,_passengers,_cargo,_price,_areas,_availability,_driverExpiry,_vehicleExpiry,_vehicleType]) { c.dispose(); }
    super.dispose();
  }

  Future<File?> _pick() async {
    final x = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1600, maxHeight: 1600);
    return x == null ? null : File(x.path);
  }

  Future<void> _choose(String key) async {
    try {
      final file = await _pick();
      if (file == null || !mounted) return;
      setState(() {
        switch (key) {
          case 'driverFront': _driverFront = file; break;
          case 'driverBack': _driverBack = file; break;
          case 'vehicleLicenseFront': _vehicleLicenseFront = file; break;
          case 'vehicleLicenseBack': _vehicleLicenseBack = file; break;
          case 'vehiclePhoto1': _vehiclePhoto1 = file; break;
          case 'vehiclePhoto2': _vehiclePhoto2 = file; break;
        }
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر اختيار الصورة: $e')));
    }
  }

  Future<String?> _upload(File? file, String folder, {bool publicImage = false}) async {
    if (file == null) return null;
    final user = dughrySupabase.auth.currentUser;
    if (user == null) throw StateError('سجّل الدخول أولاً.');
    final ext0 = file.path.split('.').last.toLowerCase();
    final ext = RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext0) ? ext0 : 'jpg';
    final path = '${user.id}/transport/${folder}-${DateTime.now().microsecondsSinceEpoch}.$ext';
    final bucket = publicImage ? 'provider-profiles' : 'provider-documents';
    await dughrySupabase.storage.from(bucket).uploadBinary(
      path, await file.readAsBytes(),
      fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg'),
    );
    return path;
  }

  Future<Map<String, dynamic>> prepareAndUpload() async {
    if (_driverFront == null || _driverBack == null || _vehicleLicenseFront == null || _vehicleLicenseBack == null) {
      throw StateError('ارفع وجهي رخصة القيادة ورخصة المركبة لاستكمال الطلب.');
    }
    if (_vehiclePhoto1 == null) throw StateError('ارفع صورة واضحة للمركبة على الأقل.');
    if (_services.isEmpty) throw StateError('اختر خدمة نقل واحدة على الأقل.');
    if (_vehicleType.text.isEmpty) throw StateError('اختر نوع المركبة.');
    setState(() => _uploading = true);
    try {
      final docs = <String, dynamic>{
        'driver_license_front': await _upload(_driverFront, 'driver-license-front'),
        'driver_license_back': await _upload(_driverBack, 'driver-license-back'),
        'vehicle_license_front': await _upload(_vehicleLicenseFront, 'vehicle-license-front'),
        'vehicle_license_back': await _upload(_vehicleLicenseBack, 'vehicle-license-back'),
        'driver_license_expiry': _driverExpiry.text.trim(),
        'vehicle_license_expiry': _vehicleExpiry.text.trim(),
      };
      final photos = <String>[
        if (_vehiclePhoto1 != null) (await _upload(_vehiclePhoto1, 'vehicle-photo', publicImage: true))!,
        if (_vehiclePhoto2 != null) (await _upload(_vehiclePhoto2, 'vehicle-photo', publicImage: true))!,
      ];
      return {
        'vehicle_type': _vehicleType.text,
        'make': _make.text.trim(), 'model': _model.text.trim(),
        'year': _year.text.trim(), 'color': _color.text.trim(),
        'plate_number': _plate.text.trim(),
        'passenger_capacity': _passengers.text.trim(),
        'cargo_capacity': _cargo.text.trim(),
        'services': _services.toList(),
        'starting_price': _price.text.trim(),
        'service_areas': _areas.text.trim(),
        'availability': _availability.text.trim(),
        'documents': docs,
        'vehicle_photo_paths': photos,
      };
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Widget _field(String label, TextEditingController c, {TextInputType? keyboard, String? hint}) =>
    Padding(padding: const EdgeInsets.only(bottom: 9), child: TextFormField(
      controller: c, keyboardType: keyboard,
      style: const TextStyle(color: Color(0xFF202020), fontWeight: FontWeight.w600),
      decoration: InputDecoration(labelText: label, hintText: hint, filled: true, fillColor: const Color(0xFFF1E2C8),
        labelStyle: const TextStyle(color: Color(0xFF202020)), hintStyle: const TextStyle(color: Color(0xFF6E6254)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD8C39F))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFC49A45), width: 2)),
      ),
    ));

  Widget _photo(String label, String key, File? file, {bool privateDoc = true}) =>
    Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: const Color(0xFFF1E2C8), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFD8C39F))),
      child: Row(children: [
        Icon(privateDoc ? Icons.verified_user_outlined : Icons.directions_car_filled_outlined, color: const Color(0xFFA77A2D)),
        const SizedBox(width: 8), Expanded(child: Text(label, style: const TextStyle(color: Color(0xFF202020), fontWeight: FontWeight.w700))),
        Text(file == null ? 'لم تُرفق' : 'تم الاختيار', style: TextStyle(color: file == null ? const Color(0xFF6E6254) : const Color(0xFF176B45), fontSize: 11)),
        IconButton(onPressed: _uploading ? null : () => _choose(key), icon: const Icon(Icons.add_a_photo_outlined, color: Color(0xFFA77A2D))),
      ]));

  @override
  Widget build(BuildContext context) {
    return Theme(data: DughryColors.originalTheme.copyWith(
      inputDecorationTheme: const InputDecorationTheme(filled: true),
      textTheme: Theme.of(context).textTheme.apply(bodyColor: const Color(0xFF202020), displayColor: const Color(0xFF202020)),
    ), child: Container(
      margin: const EdgeInsets.only(top: 14), padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: const Color(0xFFF1E2C8), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFD8C39F))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('بيانات النقل والمركبة', style: TextStyle(color: Color(0xFF17344B), fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _vehicleType.text.isEmpty ? null : _vehicleType.text,
          dropdownColor: const Color(0xFFF1E2C8),
          decoration: const InputDecoration(labelText: 'نوع المركبة', filled: true, fillColor: Color(0xFFF1E2C8)),
          items: _vehicleOptions.map((v) => DropdownMenuItem(value: v, child: Text(v, style: const TextStyle(color: Color(0xFF202020))))).toList(),
          onChanged: (v) => setState(() => _vehicleType.text = v ?? ''),
        ),
        _field('الشركة / الماركة', _make), _field('الموديل', _model),
        _field('سنة الصنع', _year, keyboard: TextInputType.number),
        _field('اللون', _color), _field('رقم اللوحة (للإدارة فقط)', _plate),
        _field('عدد الركاب', _passengers, keyboard: TextInputType.number),
        _field('الحمولة أو الوزن المسموح', _cargo),
        const Text('الخدمات التي تقدمها', style: TextStyle(color: Color(0xFF17344B), fontWeight: FontWeight.w800)),
        ..._serviceOptions.map((s) => CheckboxListTile(
          dense: true, contentPadding: EdgeInsets.zero, value: _services.contains(s),
          activeColor: const Color(0xFFC49A45), checkColor: const Color(0xFF17344B),
          title: Text(s, style: const TextStyle(color: Color(0xFF202020), fontWeight: FontWeight.w600)),
          onChanged: (v) => setState(() { if (v == true) { _services.add(s); } else { _services.remove(s); } }),
        )),
        _field('السعر المبدئي / التعريفة', _price, keyboard: TextInputType.number),
        _field('مناطق ومحافظات العمل', _areas, hint: 'مثال: المنيا، القاهرة، الجيزة'),
        _field('مواعيد التوافر', _availability),
        const SizedBox(height: 8),
        const Text('صور المركبة التي ستظهر بعد الموافقة', style: TextStyle(color: Color(0xFF17344B), fontWeight: FontWeight.w800)),
        _photo('الصورة الأولى لنفس المركبة', 'vehiclePhoto1', _vehiclePhoto1, privateDoc: false),
        _photo('صورة إضافية لنفس المركبة (اختياري)', 'vehiclePhoto2', _vehiclePhoto2, privateDoc: false),
        const SizedBox(height: 8),
        const Text('مستندات التحقق - خاصة بصاحب الحساب والإدارة فقط', style: TextStyle(color: Color(0xFF17344B), fontWeight: FontWeight.w800)),
        _photo('رخصة القيادة - الوجه الأمامي', 'driverFront', _driverFront),
        _photo('رخصة القيادة - الوجه الخلفي', 'driverBack', _driverBack),
        _photo('رخصة المركبة - الوجه الأمامي', 'vehicleLicenseFront', _vehicleLicenseFront),
        _photo('رخصة المركبة - الوجه الخلفي', 'vehicleLicenseBack', _vehicleLicenseBack),
        _field('تاريخ انتهاء رخصة القيادة', _driverExpiry, hint: 'يوم/شهر/سنة'),
        _field('تاريخ انتهاء رخصة المركبة', _vehicleExpiry, hint: 'يوم/شهر/سنة'),
        if (_uploading) const LinearProgressIndicator(color: Color(0xFFC49A45)),
      ]),
    ));
  }
}
