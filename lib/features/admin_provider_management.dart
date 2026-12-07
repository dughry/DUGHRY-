part of dughry;

typedef AdminProviderStatusCallback = Future<void> Function(
  RegistrationRequestRecord record,
  RegistrationStatus status,
  String successMessage,
  String errorMessage,
);

class AdminProviderManagementSection extends StatefulWidget {
  final List<RegistrationRequestRecord> records;
  final ValueChanged<RegistrationRequestRecord> onReview;
  final ValueChanged<RegistrationRequestRecord> onEdit;
  final ValueChanged<RegistrationRequestRecord> onDelete;
  final AdminProviderStatusCallback onStatusChanged;

  const AdminProviderManagementSection({
    required this.records,
    required this.onReview,
    required this.onEdit,
    required this.onDelete,
    required this.onStatusChanged,
  });

  @override
  State<AdminProviderManagementSection> createState() =>
      _AdminProviderManagementSectionState();
}

class _AdminProviderManagementSectionState
    extends State<AdminProviderManagementSection> {
  final TextEditingController _searchController = TextEditingController();
  String _typeFilter = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesProvider(RegistrationRequestRecord record) {
    final query = _searchController.text.trim().toLowerCase();
    final matchesText = query.isEmpty ||
        record.fullName.toLowerCase().contains(query) ||
        record.phone.toLowerCase().contains(query);
    final matchesType =
        _typeFilter == 'all' || record.role.name == _typeFilter;
    return matchesText && matchesType && record.role.isProvider;
  }

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(
          title,
          style: const TextStyle(
            color: DughryColors.goldBright,
            fontWeight: FontWeight.w900,
            fontSize: 14,
          ),
        ),
      );

  Widget _providerCard(
    RegistrationRequestRecord record, {
    required List<Widget> actions,
    VoidCallback? onTap,
  }) =>
      Card(
        color: DughryColors.royalNavyCard,
        child: ListTile(
          onTap: onTap,
          title: Text(
            record.fullName,
            style: const TextStyle(
              color: DughryColors.silverBright,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Text(
            '${record.role.labelAr} • ${record.phone}\n${record.governorateAr} • ${record.addressOrCenter}',
            style: const TextStyle(
              color: DughryColors.textSecondary,
              fontSize: 11,
            ),
          ),
          isThreeLine: true,
          trailing: Wrap(spacing: 2, children: actions),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final records = widget.records.where((r) => r.role.isProvider).toList();
    final pending = records
        .where((r) => r.status == RegistrationStatus.pendingAdmin)
        .where(_matchesProvider)
        .toList();
    final active = records
        .where((r) => r.status == RegistrationStatus.active)
        .where(_matchesProvider)
        .toList();
    final suspended = records
        .where((r) => r.status == RegistrationStatus.suspended)
        .where(_matchesProvider)
        .toList();
    final hidden = records
        .where((r) => r.status == RegistrationStatus.hidden)
        .where(_matchesProvider)
        .toList();
    final technicians =
        records.where((r) => r.role == UserRoleType.technician).length;
    final doctors =
        records.where((r) => r.role == UserRoleType.doctor).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('دليل مقدمي الخدمة وإدارة الحسابات'),
        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(color: DughryColors.textLight),
          decoration: const InputDecoration(
            hintText: 'ابحث باسم مقدم الخدمة أو رقم الهاتف',
            prefixIcon: Icon(Icons.search),
            filled: true,
            fillColor: DughryColors.royalNavyCard,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _typeFilter,
          dropdownColor: DughryColors.royalNavyCard,
          decoration: const InputDecoration(
            labelText: 'نوع مقدم الخدمة',
            filled: true,
            fillColor: DughryColors.royalNavyCard,
          ),
          items: [
            const DropdownMenuItem(value: 'all', child: Text('كل الأنواع')),
            ...UserRoleType.registrationOptions
                .where((role) => role.isProvider)
                .map((role) => DropdownMenuItem(
                      value: role.name,
                      child: Text(role.labelAr),
                    )),
          ],
          onChanged: (value) =>
              setState(() => _typeFilter = value ?? 'all'),
        ),
        const SizedBox(height: 10),
        _sectionTitle('طلبات انضمام مقدمي الخدمات'),
        Text(
          'مقدمو الخدمات: ${records.length} • الفنيون: $technicians • الأطباء: $doctors',
          style: const TextStyle(
            color: DughryColors.textSecondary,
            fontSize: 11,
          ),
        ),
        if (pending.isEmpty)
          const Padding(
            padding: EdgeInsets.all(10),
            child: Text(
              'لا توجد طلبات انضمام معلقة حالياً.',
              style: TextStyle(color: DughryColors.textSecondary),
            ),
          ),
        ...pending.map((record) => _providerCard(
              record,
              onTap: () => widget.onReview(record),
              actions: const [
                Icon(Icons.visibility_rounded,
                    color: DughryColors.goldBright),
              ],
            )),
        _sectionTitle('الحسابات النشطة'),
        ...active.map((record) => _providerCard(
              record,
              actions: [
                TextButton(
                  onPressed: () => widget.onStatusChanged(
                    record,
                    RegistrationStatus.hidden,
                    'تم إيقاف الحساب على الخادم.',
                    'تعذر إيقاف الحساب على الخادم.',
                  ),
                  child: const Text(
                    'حجب عن العملاء',
                    style: TextStyle(color: Colors.orangeAccent),
                  ),
                ),
                IconButton(
                  tooltip: 'تعديل بيانات مقدم الخدمة',
                  onPressed: () => widget.onEdit(record),
                  icon: const Icon(Icons.edit_outlined,
                      color: DughryColors.goldBright),
                ),
              ],
            )),
        _sectionTitle('الحسابات الموقوفة'),
        ...suspended.map((record) => _providerCard(
              record,
              actions: [
                TextButton(
                  onPressed: () => widget.onStatusChanged(
                    record,
                    RegistrationStatus.active,
                    'تمت إعادة التفعيل على الخادم.',
                    'تعذر إعادة تفعيل الحساب على الخادم.',
                  ),
                  child: const Text(
                    'إعادة تفعيل',
                    style: TextStyle(color: Color(0xFF8FE0B8)),
                  ),
                ),
                IconButton(
                  tooltip: 'تعديل بيانات مقدم الخدمة',
                  onPressed: () => widget.onEdit(record),
                  icon: const Icon(Icons.edit_outlined,
                      color: DughryColors.goldBright),
                ),
              ],
            )),
        _sectionTitle('مقدمو الخدمة المحجوبون'),
        ...hidden.map((record) => _providerCard(
              record,
              actions: [
                TextButton.icon(
                  onPressed: () => widget.onStatusChanged(
                    record,
                    RegistrationStatus.active,
                    'تمت إعادة مقدم الخدمة للظهور أمام العملاء.',
                    'تعذرت إعادة الظهور.',
                  ),
                  icon: const Icon(Icons.visibility_outlined,
                      color: Color(0xFF8FE0B8)),
                  label: const Text('إعادة الظهور'),
                ),
                IconButton(
                  tooltip: 'تعديل بيانات مقدم الخدمة',
                  onPressed: () => widget.onEdit(record),
                  icon: const Icon(Icons.edit_outlined,
                      color: DughryColors.goldBright),
                ),
                IconButton(
                  tooltip: 'حذف نهائي',
                  onPressed: () => widget.onDelete(record),
                  icon: const Icon(Icons.delete_forever_rounded,
                      color: Colors.redAccent),
                ),
              ],
            )),
        const SizedBox(height: 22),
      ],
    );
  }
}
