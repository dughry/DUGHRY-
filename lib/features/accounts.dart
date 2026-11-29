part of dughry;

enum RegistrationStatus {
  active('نشط ومفعل فوراً'),
  pendingAdmin('بانتظار موافقة الإدارة'),
  rejected('مرفوض - يرجى مراجعة البيانات'),
  suspended('موقوف مؤقتاً');

  final String labelAr;
  const RegistrationStatus(this.labelAr);
}

class RegistrationRequestRecord {
  final String id;
  final UserRoleType role;
  final String fullName;
  final String phone;
  final String governorateAr;
  final String addressOrCenter;
  final String primaryDetail;
  final String secondaryDetail;
  final int gracePeriodDays;
  final RegistrationStatus status;
  final DateTime createdAt;
  final String? profileImagePath;
  final bool acceptedContract;
  final String? contractVersion;
  final DateTime? acceptedAt;

  RegistrationRequestRecord({
    required this.id,
    required this.role,
    required this.fullName,
    required this.phone,
    required this.governorateAr,
    required this.addressOrCenter,
    required this.primaryDetail,
    required this.secondaryDetail,
    this.gracePeriodDays = 0,
    required this.status,
    DateTime? createdAt,
    this.profileImagePath,
    this.acceptedContract = false,
    this.contractVersion,
    this.acceptedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id, 'role': role.name, 'fullName': fullName, 'phone': phone,
    'governorateAr': governorateAr, 'addressOrCenter': addressOrCenter,
    'primaryDetail': primaryDetail, 'secondaryDetail': secondaryDetail,
    'gracePeriodDays': gracePeriodDays, 'status': status.name,
    'createdAt': createdAt.toIso8601String(), 'profileImagePath': profileImagePath,
    'acceptedContract': acceptedContract, 'contractVersion': contractVersion,
    'acceptedAt': acceptedAt?.toIso8601String(),
  };

  factory RegistrationRequestRecord.fromJson(Map<String, dynamic> json) =>
      RegistrationRequestRecord(
        id: json['id'] as String,
        role: UserRoleType.values.firstWhere((v) => v.name == json['role'], orElse: () => UserRoleType.customer),
        fullName: json['fullName'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        governorateAr: json['governorateAr'] as String? ?? '',
        addressOrCenter: json['addressOrCenter'] as String? ?? '',
        primaryDetail: json['primaryDetail'] as String? ?? '',
        secondaryDetail: json['secondaryDetail'] as String? ?? '',
        gracePeriodDays: json['gracePeriodDays'] as int? ?? 0,
        status: RegistrationStatus.values.firstWhere((v) => v.name == json['status'], orElse: () => RegistrationStatus.pendingAdmin),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
        profileImagePath: json['profileImagePath'] as String?,
        acceptedContract: json['acceptedContract'] as bool? ?? false,
        contractVersion: json['contractVersion'] as String?,
        acceptedAt: DateTime.tryParse(json['acceptedAt'] as String? ?? ''),
      );
}

class DughryPortalStore {
  static const _storageKey = 'dughry_registration_records_v1';
  static final List<RegistrationRequestRecord> records = [];
  static RegistrationRequestRecord? latestCustomerSession;
  static RegistrationRequestRecord? latestActiveSession;
  // Local prototype only. Real administrator authentication must be server-backed.

  static bool verifyAdminPasscode(String input) => false;

  static bool isAccountActive(String userId) {
    final matches = records.where((record) => record.id == userId).toList();
    return matches.isEmpty || matches.first.status == RegistrationStatus.active;
  }

  static Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonDecode(prefs.getString(_storageKey) ?? '[]') as List;
    records
      ..clear()
      ..addAll(raw.map((v) => RegistrationRequestRecord.fromJson(Map<String, dynamic>.from(v as Map))));
    latestActiveSession = records.isEmpty ? null : records.first;
    final customers = records.where((v) => v.role == UserRoleType.customer).toList();
    latestCustomerSession = customers.isEmpty ? null : customers.first;
  }

  static Future<void> persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(records.map((v) => v.toJson()).toList()));
  }

  static Future<void> addRequest(RegistrationRequestRecord record) async {
    records.insert(0, record);
    latestActiveSession = record;
    if (record.role == UserRoleType.customer) latestCustomerSession = record;
    await persist();
    await DughryNotificationStore.add(
      record.id,
      'تم استلام طلب التسجيل',
      record.role == UserRoleType.customer
          ? 'تم إنشاء حساب العميل بنجاح.'
          : 'تم استلام طلبك وسيظهر قرار الإدارة في إشعاراتك.',
    );
  }

  static Future<void> updateStatus(String id, RegistrationStatus newStatus) async {
    final idx = records.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final old = records[idx];
    final updated = RegistrationRequestRecord(
      id: old.id, role: old.role, fullName: old.fullName, phone: old.phone,
      governorateAr: old.governorateAr, addressOrCenter: old.addressOrCenter,
      primaryDetail: old.primaryDetail, secondaryDetail: old.secondaryDetail,
      gracePeriodDays: old.gracePeriodDays, status: newStatus,
      createdAt: old.createdAt, profileImagePath: old.profileImagePath,
      acceptedContract: old.acceptedContract, contractVersion: old.contractVersion,
      acceptedAt: old.acceptedAt,
    );
    records[idx] = updated;
    if (latestActiveSession?.id == id) latestActiveSession = updated;
    if (latestCustomerSession?.id == id) latestCustomerSession = updated;
    await persist();
    await DughryNotificationStore.add(
      id,
      'تحديث حالة الحساب',
      'حالة حسابك الآن: ' + newStatus.labelAr,
    );
  }
}

class RoleRegistrationForm extends StatefulWidget {
  final UserRoleType role;
  final VoidCallback onSubmitted;

  const RoleRegistrationForm({
    super.key,
    required this.role,
    required this.onSubmitted,
  });

  @override
  State<RoleRegistrationForm> createState() => _RoleRegistrationFormState();
}

class _RoleRegistrationFormState extends State<RoleRegistrationForm> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _activityOrSpecCtrl = TextEditingController();
  final _secondaryCtrl = TextEditingController();

  String _selectedGov = DughryLocationStore.currentGovernorate.nameAr;
  String _merchantCategory = 'مواد غذائية وسوبر ماركت';
  int _graceDays = 15;
  int _experienceYears = 3;
  File? _profileImage;
  bool _acceptedContract = false;
  final ImagePicker _imagePicker = ImagePicker();

  final List<String> _merchantCategories = [
    'مواد غذائية وسوبر ماركت',
    'مستلزمات منزلية وأجهزة',
    'ملابس وأحذية',
    'مواد بناء وتشطيبات',
    'إلكترونيات وهواتف',
  ];

  final List<String> _medicalSpecialties = [
    'طب عام وأسرة',
    'باطنة وقلب',
    'أطفال وحديثي الولادة',
    'عظام وعلاج طبيعي',
    'أسنان وجراحة فم',
    'نساء وتوليد',
  ];

  final List<String> _technicianCrafts = [
    'كهرباء منازل ولوحات',
    'سباكة وصيانة صحية',
    'تكييف وتبريد',
    'نجارة وألوميتال',
    'صيانة أجهزة منزلية وموبايل',
  ];

  @override
  void initState() {
    super.initState();
    _addressCtrl.text = DughryLocationStore.selectedCenter;
    if (widget.role == UserRoleType.doctor) {
      _activityOrSpecCtrl.text = _medicalSpecialties.first;
    } else if (widget.role == UserRoleType.technician) {
      _activityOrSpecCtrl.text = _technicianCrafts.first;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _activityOrSpecCtrl.dispose();
    _secondaryCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickProfileImage() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (picked != null && mounted) {
        setState(() => _profileImage = File(picked.path));
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح الاستوديو. حاول مرة أخرى.')),
      );
    }
  }

  Future<void> _submitForm() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final isCustomer = widget.role == UserRoleType.customer;
    if (!isCustomer && !_acceptedContract) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يجب قراءة اتفاقية دوجري والموافقة عليها أولاً.'),
        ),
      );
      return;
    }
    final primaryDetail = switch (widget.role) {
      UserRoleType.merchant => _merchantCategory,
      UserRoleType.doctor => _activityOrSpecCtrl.text.trim().isEmpty
          ? _medicalSpecialties.first
          : _activityOrSpecCtrl.text.trim(),
      UserRoleType.technician => _activityOrSpecCtrl.text.trim().isEmpty
          ? _technicianCrafts.first
          : _activityOrSpecCtrl.text.trim(),
      UserRoleType.customer => 'حساب عميل مباشر',
      UserRoleType.admin => 'إدارة المنصة',
    };

    final secondaryDetail = switch (widget.role) {
      UserRoleType.merchant => _activityOrSpecCtrl.text.trim().isEmpty
          ? 'نشاط تجاري معتمد في $_selectedGov'
          : _activityOrSpecCtrl.text.trim(),
      UserRoleType.doctor => _secondaryCtrl.text.trim().isEmpty
          ? 'قيد نقابة الأطباء'
          : _secondaryCtrl.text.trim(),
      UserRoleType.technician =>
        'خبرة $_experienceYears سنوات - ${_secondaryCtrl.text.trim().isEmpty ? _addressCtrl.text.trim() : _secondaryCtrl.text.trim()}',
      UserRoleType.customer => _secondaryCtrl.text.trim(),
      UserRoleType.admin => _secondaryCtrl.text.trim(),
    };

    final record = RegistrationRequestRecord(
      id: 'REQ-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}',
      role: widget.role,
      fullName: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      governorateAr: _selectedGov,
      addressOrCenter: _addressCtrl.text.trim(),
      primaryDetail: primaryDetail,
      secondaryDetail: secondaryDetail,
      gracePeriodDays: widget.role == UserRoleType.merchant ? _graceDays : 0,
      status: isCustomer
          ? RegistrationStatus.active
          : RegistrationStatus.pendingAdmin,
      profileImagePath: _profileImage?.path,
      acceptedContract: !isCustomer && _acceptedContract,
      contractVersion: isCustomer ? null : 'DEMO-1.0',
      acceptedAt: isCustomer ? null : DateTime.now(),
    );

    await DughryPortalStore.addRequest(record);
    widget.onSubmitted();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: DughryColors.royalNavyCard,
        content: Text(
          isCustomer
              ? 'تم إنشاء سجل حساب تجريبي على هذا الجهاز'
              : 'تم حفظ طلب التسجيل تجريبياً على هذا الجهاز (${record.status.labelAr})',
          style: const TextStyle(color: DughryColors.textLight),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final govNames = DughryLocationStore.governorates
        .map((g) => g.nameAr)
        .toSet()
        .toList();
    if (!govNames.contains(_selectedGov) && govNames.isNotEmpty) {
      _selectedGov = govNames.first;
    }

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'تسجيل حساب ${widget.role.labelAr}',
            style: const TextStyle(
              color: DughryColors.silverBright,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'الاسم الكامل',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'يرجى إدخال الاسم' : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'رقم الهاتف',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
            validator: (v) =>
                (v == null || v.trim().length < 8) ? 'رقم هاتف غير صحيح' : null,
          ),
          if (widget.role != UserRoleType.admin) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DughryColors.royalNavyCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: DughryColors.borderSubtle),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 29,
                    backgroundColor: DughryColors.royalNavySurface,
                    backgroundImage: _profileImage == null
                        ? null
                        : FileImage(_profileImage!),
                    child: _profileImage == null
                        ? const Icon(
                            Icons.person_rounded,
                            color: DughryColors.silverBright,
                            size: 28,
                          )
                        : null,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'الصورة الشخصية أو شعار النشاط',
                          style: TextStyle(
                            color: DughryColors.textLight,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'اختياري - يمكنك إضافتها أو تخطيها',
                          style: TextStyle(
                            color: DughryColors.textSecondary,
                            fontSize: 10,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _pickProfileImage,
                          icon: const Icon(Icons.photo_library_outlined, size: 17),
                          label: const Text('اختيار من الاستوديو'),
                        ),
                      ],
                    ),
                  ),
                  if (_profileImage != null)
                    IconButton(
                      tooltip: 'حذف الصورة',
                      onPressed: () => setState(() => _profileImage = null),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: DughryColors.crimsonRed,
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _selectedGov,
            dropdownColor: DughryColors.royalNavyCard,
            decoration: const InputDecoration(
              labelText: 'المحافظة',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
            items: govNames
                .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                .toList(),
            onChanged: (val) {
              if (val != null) setState(() => _selectedGov = val);
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _addressCtrl,
            decoration: const InputDecoration(
              labelText: 'المركز أو العنوان التفصيلي',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'يرجى إدخال العنوان' : null,
          ),
          if (widget.role == UserRoleType.merchant) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _merchantCategory,
              dropdownColor: DughryColors.royalNavyCard,
              decoration: const InputDecoration(
                labelText: 'تصنيف النشاط التجاري',
                filled: true,
                fillColor: DughryColors.royalNavyCard,
              ),
              items: _merchantCategories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _merchantCategory = val);
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(child: Text('فترة سماح مجانية (بالأيام):')),
                ChoiceChip(
                  label: const Text('15 يوم'),
                  selected: _graceDays == 15,
                  onSelected: (_) => setState(() => _graceDays = 15),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('30 يوم'),
                  selected: _graceDays == 30,
                  onSelected: (_) => setState(() => _graceDays = 30),
                ),
              ],
            ),
          ],
          if (widget.role == UserRoleType.doctor ||
              widget.role == UserRoleType.technician) ...[
            const SizedBox(height: 10),
            TextFormField(
              controller: _activityOrSpecCtrl,
              decoration: InputDecoration(
                labelText: widget.role == UserRoleType.doctor
                    ? 'التخصص الطبي'
                    : 'الحرفة / مجال الصيانة',
                filled: true,
                fillColor: DughryColors.royalNavyCard,
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _secondaryCtrl,
              decoration: InputDecoration(
                labelText: widget.role == UserRoleType.doctor
                    ? 'رقم القيد أو بيانات العيادة'
                    : 'نطاق العمل أو ملاحظات الخبرة',
                filled: true,
                fillColor: DughryColors.royalNavyCard,
              ),
            ),
          ],
          if (widget.role == UserRoleType.technician) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('سنوات الخبرة: '),
                Expanded(
                  child: Slider(
                    value: _experienceYears.toDouble(),
                    min: 1,
                    max: 25,
                    divisions: 24,
                    label: '$_experienceYears',
                    onChanged: (v) =>
                        setState(() => _experienceYears = v.round()),
                  ),
                ),
                Text('$_experienceYears سنة'),
              ],
            ),
          ],
          if (widget.role != UserRoleType.customer &&
              widget.role != UserRoleType.admin) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: DughryColors.royalNavyCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: DughryColors.silverPrimary.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'اتفاقية مقدم الخدمة - إصدار تجريبي 1.0',
                    style: TextStyle(
                      color: DughryColors.silverBright,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'التسجيل في دوجري مجاني حالياً، والعمولة الحالية 0%. أي رسوم أو نسب مستقبلية يجب توضيحها في اتفاقية جديدة والحصول على موافقتك قبل تطبيقها.',
                    style: TextStyle(
                      color: DughryColors.textSecondary,
                      fontSize: 11,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 7),
                  CheckboxListTile(
                    value: _acceptedContract,
                    onChanged: (value) => setState(
                      () => _acceptedContract = value ?? false,
                    ),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: DughryColors.silverPrimary,
                    checkColor: DughryColors.royalNavyDeep,
                    title: const Text(
                      'قرأت الشروط وأوافق على اتفاقية دوجري',
                      style: TextStyle(
                        color: DughryColors.textLight,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _submitForm,
            style: ElevatedButton.styleFrom(
              backgroundColor: DughryColors.silverPrimary,
              foregroundColor: DughryColors.royalNavyDeep,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text(
              'إرسال الطلب',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}


class DughryAdminAccountsScreen extends StatefulWidget {
  const DughryAdminAccountsScreen({super.key});
  @override
  State<DughryAdminAccountsScreen> createState() => _DughryAdminAccountsScreenState();
}

class _DughryAdminAccountsScreenState extends State<DughryAdminAccountsScreen> {
  Future<void> _setStatus(RegistrationRequestRecord record, RegistrationStatus status) async {
    await DughryPortalStore.updateStatus(record.id, status);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final records = List<RegistrationRequestRecord>.of(DughryPortalStore.records);
    return Scaffold(
      appBar: AppBar(title: const Text('إدارة حسابات العملاء ومقدمي الخدمات')),
      body: records.isEmpty
        ? const Center(child: Text('لا توجد حسابات مسجلة حتى الآن'))
        : ListView.builder(
          padding: const EdgeInsets.all(12), itemCount: records.length,
          itemBuilder: (context, index) {
            final record = records[index];
            final statusColor = record.status == RegistrationStatus.active
                ? DughryColors.successGreen
                : record.status == RegistrationStatus.pendingAdmin
                    ? DughryColors.goldBright
                    : DughryColors.crimsonRed;
            return Card(
              color: DughryColors.royalNavyCard,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(record.fullName, style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w900))),
                    Text(record.status.labelAr, style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11)),
                  ]),
                  const SizedBox(height: 6),
                  Text(record.role.labelAr + ' • ' + record.phone, style: const TextStyle(color: DughryColors.textLight, fontSize: 12)),
                  Text(record.governorateAr + ' • ' + record.addressOrCenter, style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                  Text(record.primaryDetail + ' • ' + record.secondaryDetail, style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                  Text('تاريخ الطلب: ' + record.createdAt.toString(), style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
                  if (record.role != UserRoleType.customer)
                    Text('العقد: ' + (record.acceptedContract ? 'موافق عليه - ' + (record.contractVersion ?? '') : 'غير مكتمل') +
                      ' • فترة السماح: ' + record.gracePeriodDays.toString() + ' يوم',
                      style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 7, runSpacing: 6, children: [
                    if (record.status == RegistrationStatus.pendingAdmin)
                      FilledButton(onPressed: () => _setStatus(record, RegistrationStatus.active), child: const Text('اعتماد')),
                    if (record.status == RegistrationStatus.active)
                      OutlinedButton(onPressed: () => _setStatus(record, RegistrationStatus.suspended), child: const Text('إيقاف الحساب')),
                    if (record.status == RegistrationStatus.suspended)
                      FilledButton(onPressed: () => _setStatus(record, RegistrationStatus.active), child: const Text('إعادة التفعيل')),
                    if (record.status == RegistrationStatus.rejected)
                      OutlinedButton(onPressed: () => _setStatus(record, RegistrationStatus.pendingAdmin), child: const Text('إعادة للمراجعة')),
                    if (record.status != RegistrationStatus.rejected)
                      TextButton(onPressed: () => _setStatus(record, RegistrationStatus.rejected), child: const Text('رفض الطلب')),
                  ]),
                ]),
              ),
            );
          },
        ),
    );
  }
}
