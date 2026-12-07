part of dughry;

class _AdminPreviewPanel extends StatefulWidget {
  final VoidCallback onLogout;
  const _AdminPreviewPanel({required this.onLogout});

  @override
  State<_AdminPreviewPanel> createState() => _AdminPreviewPanelState();
}

class _AdminPreviewPanelState extends State<_AdminPreviewPanel> {
  String _areaGovId = 'cairo';
  bool _loadingRemoteRequests = true;
  String? _remoteRequestsError;
  final TextEditingController _areaSearchController = TextEditingController();
  final TextEditingController _providerSearchController = TextEditingController();
  String _providerTypeFilter = 'all';
  bool _loadingCustomers = false;
  String? _customersError;
  List<Map<String, dynamic>> _customers = [];

  @override
  void initState() {
    super.initState();
    DughryNotificationStore.items.addListener(_handleAdminNotificationsChanged);
    _loadRemoteRequests();
  }

  void _handleAdminNotificationsChanged() {
    if (!mounted) return;
    unawaited(_loadRemoteRequests());
  }

  Future<void> _loadRemoteRequests() async {
    try {
      await DughryPortalStore.refreshRemoteRequests();
      await DughryMarketplaceStore.refreshRemoteAdminListings();
      await DughryAppStateStore.refreshRemoteOrders();
      await _loadCustomers();
      if (mounted) {
        setState(() {
          _loadingRemoteRequests = false;
          _remoteRequestsError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingRemoteRequests = false;
          _remoteRequestsError = 'تعذر تحميل الطلبات من الخادم. تحقق من صلاحية حساب الإدارة والاتصال.';
        });
      }
    }
  }

  Future<void> _loadCustomers() async {
    if (!DughryPortalStore.isAdminAuthenticated) return;
    if (mounted) setState(() { _loadingCustomers = true; _customersError = null; });
    try {
      final rows = await dughryAdminSupabase.from('customer_profiles')
          .select('user_id,full_name,phone,governorate_ar,center_ar,created_at,account_status,profile_image_path')
          .order('created_at', ascending: false);
      if (mounted) setState(() {
        _customers = (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
        _loadingCustomers = false;
      });
    } catch (_) {
      if (mounted) setState(() { _customersError = 'تعذر تحميل قائمة العملاء.'; _loadingCustomers = false; });
    }
  }

  Future<void> _setCustomerStatus(Map<String, dynamic> customer) async {
    if (!DughryPortalStore.isAdminAuthenticated) return;
    final userId = customer['user_id']?.toString();
    if (userId == null || userId.isEmpty) return;
    final suspended = customer['account_status'] == 'suspended';
    final nextStatus = suspended ? 'active' : 'suspended';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: Text(suspended ? 'إعادة تفعيل العميل؟' : 'إيقاف العميل مؤقتًا؟',
          style: const TextStyle(color: DughryColors.silverBright)),
        content: Text(
          suspended
              ? 'سيتمكن العميل من استخدام حسابه مرة أخرى، مع الاحتفاظ ببياناته وطلباته.'
              : 'سيُمنع العميل من استخدام حسابه مؤقتًا، دون حذف الحساب أو الطلبات أو السجل.',
          style: const TextStyle(color: DughryColors.textLight)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(suspended ? 'إعادة التفعيل' : 'إيقاف مؤقت')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final changed = await dughryAdminSupabase.from('customer_profiles')
          .update({'account_status': nextStatus})
          .eq('user_id', userId)
          .select('user_id');
      if ((changed as List).isEmpty) {
        throw StateError('لم يتم تحديث حالة العميل. تحقق من صلاحيات الإدارة.');
      }
      if (!mounted) return;
      setState(() {
        final index = _customers.indexWhere((item) => item['user_id']?.toString() == userId);
        if (index >= 0) _customers[index] = {..._customers[index], 'account_status': nextStatus};
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(suspended ? 'تمت إعادة تفعيل حساب العميل.' : 'تم إيقاف حساب العميل مؤقتًا.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تعذر تحديث حالة العميل: $error'),
      ));
    }
  }

  @override
  void dispose() {
    DughryNotificationStore.items.removeListener(_handleAdminNotificationsChanged);
    _areaSearchController.dispose();
    _providerSearchController.dispose();
    super.dispose();
  }

  Future<void> _showCategoryEditor([DughryCategoryItem? category]) async {
    final titleController = TextEditingController(text: category?.titleAr ?? '');
    final groupController = TextEditingController(text: category?.groupType ?? 'عام');
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: Text(category == null ? 'إضافة قسم جديد' : 'تعديل القسم',
          style: const TextStyle(color: DughryColors.silverBright)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleController, autofocus: true,
              style: const TextStyle(color: DughryColors.textLight),
              decoration: const InputDecoration(labelText: 'اسم القسم')),
            TextField(controller: groupController,
              style: const TextStyle(color: DughryColors.textLight),
              decoration: const InputDecoration(labelText: 'نوع الخدمة / المجموعة')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حفظ')),
        ],
      ),
    );
    final title = titleController.text.trim();
    final group = groupController.text.trim();
    titleController.dispose();
    groupController.dispose();
    if (result != true || title.isEmpty || group.isEmpty) return;
    if (category == null) {
      await DughryAppStateStore.addCategory(title, group);
    } else {
      await DughryAppStateStore.renameCategory(category.id, title, group);
    }
    if (mounted) setState(() {});
  }

  Future<void> _deleteCategory(DughryCategoryItem category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: const Text('حذف القسم؟', style: TextStyle(color: DughryColors.silverBright)),
        content: Text('سيتم حذف قسم "${category.titleAr}" من قائمة الأقسام.',
          style: const TextStyle(color: DughryColors.textLight)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed == true) {
      await DughryAppStateStore.deleteCategory(category.id);
      if (mounted) setState(() {});
    }
  }
  Future<void> _editProvider(RegistrationRequestRecord record) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: DughryColors.royalNavyDeep,
        child: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: ProviderProfileEditor(
              providerId: record.id,
              adminMode: true,
              onChanged: () {
                unawaited(_loadRemoteRequests());
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteProvider(RegistrationRequestRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: const Text('حذف نهائي لا يمكن التراجع عنه؟',
          style: TextStyle(color: DughryColors.silverBright)),
        content: Text('سيُحذف ملف مقدم الخدمة وصوره وخدماته وطلباته وسجلاته المالية المرتبطة نهائيًا. إذا كان نفس حساب Google مستخدمًا أيضًا كحساب عميل أو يملك إعلانات سوق، سنحافظ على حساب العميل وإعلاناته. لا يمكن التراجع عن حذف بيانات مقدم الخدمة.',
          style: const TextStyle(color: DughryColors.textLight)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await DughryPortalStore.deleteRemoteRecord(record.id);
        if (mounted) {
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم حذف الحساب من خادم دوجري.')),
          );
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تعذر حذف الحساب من الخادم: $error')),
          );
        }
      }
    }
  }

  Future<void> _reviewApplicant(RegistrationRequestRecord record) async {
    final imagePath = record.profileImagePath;
    final hasImage = imagePath != null && File(imagePath).existsSync();
    final decision = await showDialog<RegistrationStatus>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: Text(record.fullName, style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w900)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasImage)
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.file(File(imagePath), width: 112, height: 112, fit: BoxFit.cover),
                  ),
                ),
              if (hasImage) const SizedBox(height: 12),
              _applicantInfo('نوع الحساب', record.role.labelAr),
              _applicantInfo('رقم الهاتف', record.phone),
              _applicantInfo('المحافظة', record.governorateAr),
              _applicantInfo('المركز / العنوان', record.addressOrCenter),
              _applicantInfo('النشاط / التخصص', record.primaryDetail),
              _applicantInfo('التفاصيل الإضافية', record.secondaryDetail),
              _applicantInfo('تاريخ التقديم', record.createdAt.toString()),
              if (record.role != UserRoleType.customer) ...[
                _applicantInfo('العقد', record.acceptedContract ? 'موافق عليه' : 'لم تتم الموافقة'),
                _applicantInfo('إصدار العقد', record.contractVersion ?? 'غير محدد'),
                _applicantInfo('فترة السماح', '${record.gracePeriodDays} يوم'),
                _applicantInfo('تاريخ الموافقة', record.acceptedAt?.toString() ?? 'غير مسجل'),
              ],
              if (!hasImage && imagePath != null)
                const Text('تعذر عرض الصورة المرفوعة من هذا الجهاز.', style: TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق')),
          if (DughryPortalStore.isAdminAuthenticated) ...[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, RegistrationStatus.rejected),
              child: const Text('رفض', style: TextStyle(color: Colors.redAccent)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, RegistrationStatus.active),
              child: const Text('اعتماد'),
            ),
          ] else
            const Padding(
              padding: EdgeInsets.only(left: 8, right: 8, bottom: 8),
              child: Text(
                'المعاينة للعرض فقط؛ يلزم تسجيل دخول إداري موثّق لاتخاذ قرار.',
                style: TextStyle(color: DughryColors.textSecondary, fontSize: 11),
              ),
            ),
        ],
      ),
    );
    if (decision != null) {
      try {
        await DughryPortalStore.updateRemoteStatus(record.id, decision);
        if (mounted) {
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم حفظ قرار المراجعة على خادم دوجري.')),
          );
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذر حفظ القرار على الخادم. لم يتم اعتماد الطلب.')),
          );
        }
      }
    }
  }

  Future<void> _showPendingListingsDialog() async {
    final pending = DughryMarketplaceStore.listings
        .where((item) => item.status == MarketListingStatus.pending)
        .toList();
    if (pending.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا توجد إعلانات معلقة للمراجعة.')),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: const Text('إعلانات السوق المعلقة',
            style: TextStyle(color: DughryColors.silverBright)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: pending.length,
            separatorBuilder: (_, __) => const Divider(color: Colors.white24),
            itemBuilder: (context, index) {
              final item = pending[index];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.title,
                    style: const TextStyle(color: DughryColors.textLight)),
                subtitle: Text(
                  '${item.sellerName} • ${item.governorateAr} • ${item.price.toStringAsFixed(0)} ج.م',
                  style: const TextStyle(color: DughryColors.textSecondary),
                ),
                trailing: const Icon(Icons.chevron_left,
                    color: DughryColors.silverBright),
                onTap: () {
                  Navigator.of(dialogContext).pop();
                  _showListingReviewDialog(item);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Future<void> _showListingReviewDialog(DughryMarketListing item) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: Text(item.title,
            style: const TextStyle(color: DughryColors.silverBright)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _applicantInfo('الوصف', item.description),
              _applicantInfo('صاحب الإعلان', item.sellerName),
              _applicantInfo('المحافظة', item.governorateAr),
              _applicantInfo('السعر', '${item.price.toStringAsFixed(0)} ج.م'),
              const Text(
                'رقم هاتف البائع غير متاح في شاشة المراجعة الحالية.',
                style: TextStyle(color: DughryColors.textSecondary, fontSize: 11),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إغلاق'),
          ),
          TextButton(
            onPressed: () async {
              try {
                await DughryMarketplaceStore.setStatus(
                    item.id, MarketListingStatus.rejected);
                if (mounted) setState(() {});
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              } catch (error) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('تعذر رفض الإعلان: $error')),
                  );
                }
              }
            },
            child: const Text('رفض'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await DughryMarketplaceStore.setStatus(
                    item.id, MarketListingStatus.approved);
                if (mounted) setState(() {});
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              } catch (error) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('تعذر اعتماد الإعلان: $error')),
                  );
                }
              }
            },
            child: const Text('اعتماد'),
          ),
        ],
      ),
    );
  }

  Future<void> _showPendingApplicantsDialog() async {
    final pending = DughryPortalStore.records
        .where((record) => record.status == RegistrationStatus.pendingAdmin)
        .toList();
    if (pending.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا توجد طلبات انضمام معلقة حالياً.')),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: const Text('طلبات الانضمام المعلقة',
            style: TextStyle(color: DughryColors.silverBright)),
        content: SizedBox(
          width: double.maxFinite,
          height: 320,
          child: ListView(
            children: pending.map((record) => ListTile(
              title: Text(record.fullName,
                  style: const TextStyle(color: DughryColors.textLight)),
              subtitle: Text(
                '${record.role.labelAr} • ${record.phone}',
                style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11),
              ),
              trailing: const Icon(Icons.chevron_left, color: DughryColors.goldBright),
              onTap: () {
                Navigator.pop(dialogContext);
                _reviewApplicant(record);
              },
            )).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Widget _applicantInfo(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: DughryColors.goldBright, fontSize: 10, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        SelectableText(value.isEmpty ? 'غير مسجل' : value, style: const TextStyle(color: DughryColors.textLight, fontSize: 12)),
      ],
    ),
  );

  Future<void> _deleteOrder(DughryOrderRecord order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: const Text('حذف الطلب؟',
          style: TextStyle(color: DughryColors.silverBright)),
        content: Text('سيتم حذف الطلب ${order.orderId} وتفاصيل المنتجات التابعة له نهائيًا.',
          style: const TextStyle(color: DughryColors.textLight)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: DughryColors.crimsonRed),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await DughryAppStateStore.deleteRemoteOrder(order.orderId);
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حذف الطلب.')),
        );
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حذف الطلب: $error')),
      );
    }
  }

  Future<void> _saveOrderChanges(
    String orderId,
    Map<String, dynamic> changes,
  ) async {
    try {
      await DughryAppStateStore.updateOrderWorkflow(orderId, changes);
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ تحديث الطلب: $error')),
        );
      }
    }
  }

  Future<void> _editOrderCommission(DughryOrderRecord order) async {
    final controller = TextEditingController(
      text: order.commissionRate.toStringAsFixed(2),
    );
    final rate = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: const Text('نسبة دوجري على الطلب',
          style: TextStyle(color: DughryColors.silverBright)),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'النسبة المئوية',
            suffixText: '%',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text.trim());
              if (value != null && value >= 0 && value <= 100) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (rate == null) return;
    final amount = order.totalAmount * rate / 100;
    await _saveOrderChanges(order.orderId, {
      'commission_rate': rate,
      'commission_amount': amount,
    });
  }

  @override
  Widget build(BuildContext context) {
    final records = DughryPortalStore.records;
    final pending = records.where((r) => r.status == RegistrationStatus.pendingAdmin).toList();
    final providersCount = records.where((r) => r.role.isProvider).length;
    final technicians = records.where((r) => r.role == UserRoleType.technician).length;
    final doctors = records.where((r) => r.role == UserRoleType.doctor).length;
    final pendingListings = DughryMarketplaceStore.listings
        .where((item) => item.status == MarketListingStatus.pending).toList();
    final managedListings = DughryMarketplaceStore.listings
        .where((item) => item.status == MarketListingStatus.approved ||
            item.status == MarketListingStatus.suspended ||
            item.status == MarketListingStatus.sold)
        .toList();
    final orders = DughryAppStateStore.orders;
    final confirmedCommission = orders
        .where((order) => order.deliveryStatus == 'delivered' && order.paymentStatus == 'confirmed')
        .fold<double>(0, (sum, order) => sum + order.commissionAmount);
    final pendingCommission = orders
        .where((order) => order.paymentStatus != 'confirmed' && order.adminApprovalStatus == 'approved')
        .fold<double>(0, (sum, order) => sum + order.commissionAmount);
    final centers = DughryLocationStore.areasForGovernorate(_areaGovId);
    final query = _areaSearchController.text.trim();
    final filteredCenters = query.isEmpty
        ? centers
        : centers.where((center) => center.contains(query)).toList();
    final providerSearch = _providerSearchController.text.trim().toLowerCase();
    bool matchesProvider(RegistrationRequestRecord record) {
      final matchesText = providerSearch.isEmpty ||
          record.fullName.toLowerCase().contains(providerSearch) ||
          record.phone.toLowerCase().contains(providerSearch);
      final matchesType = _providerTypeFilter == 'all' ||
          record.role.name == _providerTypeFilter;
      return matchesText && matchesType && record.role.isProvider;
    }

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * .88,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  const Icon(Icons.admin_panel_settings_rounded,
                      color: DughryColors.goldBright, size: 28),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('لوحة إدارة دوجري',
                      style: TextStyle(color: DughryColors.silverBright,
                        fontSize: 18, fontWeight: FontWeight.w900)),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onLogout,
                    icon: const Icon(Icons.logout_rounded, color: Colors.white, size: 18),
                    label: const Text('تسجيل الخروج',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: DughryColors.goldBright.withValues(alpha: .8)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 22),
                children: [
                  if (_loadingRemoteRequests)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (_remoteRequestsError != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF493967).withValues(alpha: .35),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orangeAccent),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(_remoteRequestsError!, style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
                          TextButton.icon(
                            onPressed: _loadRemoteRequests,
                            icon: const Icon(Icons.refresh),
                            label: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF493967).withValues(alpha: .35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: DughryColors.goldPrimary.withValues(alpha: .55)),
                    ),
                    child: const Text(
                      'طلبات مقدمي الخدمات تُحمّل من قاعدة بيانات دوجري. بعض إعدادات الأقسام والطلبات التجارية ما زالت محلية في هذه المرحلة.',
                      style: TextStyle(color: DughryColors.textLight, fontSize: 11, height: 1.5),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    _adminMetric('طلبات الانضمام', '${pending.length}', onTap: _showPendingApplicantsDialog),
                    const SizedBox(width: 6),
                    _adminMetric('إعلانات معلقة', '${pendingListings.length}', onTap: _showPendingListingsDialog),
                    const SizedBox(width: 6),
                    _adminMetric('طلبات العملاء', '${orders.length}', onTap: _loadRemoteRequests),
                  ]),
                  const SizedBox(height: 18),
                  // The database applies owner-admin RLS before this report is returned.
                  const _AdminFinancePanel(),
                  const SizedBox(height: 18),
                  _adminSectionTitle('إدارة الأقسام والخدمات'),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: () => _showCategoryEditor(),
                      icon: const Icon(Icons.add),
                      label: const Text('إضافة قسم جديد'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...DughryAppStateStore.categories.map((category) => Card(
                    color: DughryColors.royalNavyCard,
                    child: Row(children: [
                      Expanded(child: SwitchListTile(
                        dense: true,
                        activeColor: DughryColors.goldBright,
                        title: Text(category.titleAr,
                          style: const TextStyle(color: DughryColors.textLight, fontSize: 12)),
                        subtitle: Text(
                          DughryAppStateStore.isCategoryVisible(category.id)
                              ? 'ظاهر للعملاء' : 'مخفي عن العملاء',
                          style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
                        value: DughryAppStateStore.isCategoryVisible(category.id),
                        onChanged: (visible) async {
                          await DughryAppStateStore.setCategoryVisibility(category.id, visible);
                          if (mounted) setState(() {});
                        },
                      )),
                      IconButton(
                        tooltip: 'تعديل القسم',
                        onPressed: () => _showCategoryEditor(category),
                        icon: const Icon(Icons.edit_outlined, color: DughryColors.silverBright)),
                      IconButton(
                        tooltip: 'حذف القسم',
                        onPressed: () => _deleteCategory(category),
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
                    ]),
                  )),
                  const SizedBox(height: 18),
                  _adminSectionTitle('إعلانات سوق دوجري المفتوح'),
                  Text('الإعلانات المعلقة: ${pendingListings.length}',
                    style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                  if (pendingListings.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('لا توجد إعلانات جديدة للمراجعة.',
                        style: TextStyle(color: DughryColors.textSecondary)),
                    ),
                  ...pendingListings.map((item) => Card(
                    color: DughryColors.royalNavyCard,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(item.title, style: const TextStyle(
                          color: DughryColors.silverBright, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 4),
                        Text('${item.description}\n${item.sellerName} • ${item.sellerPhone}\n${item.price.toStringAsFixed(0)} ج.م • ${item.governorateAr}',
                          style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                        Wrap(spacing: 6, children: [
                          TextButton.icon(
                            onPressed: () async {
                              await DughryMarketplaceStore.setStatus(item.id, MarketListingStatus.approved);
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.check_circle, color: Color(0xFF8FE0B8)),
                            label: const Text('اعتماد')),
                          TextButton.icon(
                            onPressed: () async {
                              await DughryMarketplaceStore.setStatus(item.id, MarketListingStatus.rejected);
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.block, color: Colors.orangeAccent),
                            label: const Text('رفض')),
                          TextButton.icon(
                            onPressed: () async {
                              await DughryMarketplaceStore.setStatus(item.id, MarketListingStatus.suspended);
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.visibility_off_outlined, color: Colors.orangeAccent),
                            label: const Text('إخفاء')),
                        ]),
                      ]),
                    ),
                  )),
                  const SizedBox(height: 18),
                  _adminSectionTitle('الإعلانات المنشورة والتحكم فيها'),
                  if (managedListings.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('لا توجد إعلانات منشورة أو مخفية حاليًا.',
                        style: TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                    ),
                  ...managedListings.map((item) => Card(
                    color: DughryColors.royalNavyCard,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(child: Text(item.title,
                              style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w900))),
                            Text(item.status.labelAr,
                              style: const TextStyle(color: DughryColors.goldBright, fontSize: 10, fontWeight: FontWeight.w800)),
                          ]),
                          const SizedBox(height: 4),
                          Text('${item.sellerName} • ${item.price.toStringAsFixed(0)} ج.م • ${item.governorateAr}',
                            style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                          Wrap(spacing: 4, runSpacing: 2, children: [
                            if (item.status == MarketListingStatus.approved)
                              TextButton.icon(
                                onPressed: () async {
                                  try {
                                    await DughryMarketplaceStore.setStatus(item.id, MarketListingStatus.sold);
                                    if (mounted) setState(() {});
                                  } catch (error) {
                                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('تعذر إخفاء الإعلان بعد البيع: $error')));
                                  }
                                },
                                icon: const Icon(Icons.check_circle_outline, color: Color(0xFF8FE0B8)),
                                label: const Text('تم البيع'),
                              ),
                            if (item.status == MarketListingStatus.approved)
                              TextButton.icon(
                                onPressed: () async {
                                  try {
                                    await DughryMarketplaceStore.setStatus(item.id, MarketListingStatus.suspended);
                                    if (mounted) setState(() {});
                                  } catch (error) {
                                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('تعذر إخفاء الإعلان: $error')));
                                  }
                                },
                                icon: const Icon(Icons.visibility_off_outlined, color: Colors.orangeAccent),
                                label: const Text('إخفاء الإعلان'),
                              ),
                            if (item.status == MarketListingStatus.suspended)
                              TextButton.icon(
                                onPressed: () async {
                                  try {
                                    await DughryMarketplaceStore.setStatus(item.id, MarketListingStatus.approved);
                                    if (mounted) setState(() {});
                                  } catch (error) {
                                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('تعذر إعادة نشر الإعلان: $error')));
                                  }
                                },
                                icon: const Icon(Icons.visibility_outlined, color: Color(0xFF8FE0B8)),
                                label: const Text('إعادة نشر'),
                              ),
                          ]),
                        ],
                      ),
                    ),
                  )),
                  const SizedBox(height: 18),
                  _adminSectionTitle('العملاء المسجلون'),
                  Card(
                    color: DughryColors.royalNavyCard,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text('عدد العملاء: ${_customers.length}',
                            style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w900))),
                          IconButton(onPressed: _loadingCustomers ? null : _loadCustomers,
                            icon: const Icon(Icons.refresh, color: DughryColors.goldBright)),
                        ]),
                        if (_loadingCustomers) const LinearProgressIndicator(),
                        if (_customersError != null) Text(_customersError!,
                          style: const TextStyle(color: Colors.orangeAccent)),
                        if (_customers.isEmpty && !_loadingCustomers)
                          const Text('لا توجد حسابات عملاء على الخادم حتى الآن.',
                            style: TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                        ..._customers.map((customer) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: FutureBuilder<String?>(
                            future: () async {
                              final imagePath = customer['profile_image_path'] as String?;
                              if (imagePath == null || imagePath.isEmpty) return null;
                              try {
                                return await dughryAdminSupabase.storage
                                    .from('customer-profiles')
                                    .createSignedUrl(imagePath, 3600);
                              } catch (_) {
                                return null;
                              }
                            }(),
                            builder: (context, snapshot) => CircleAvatar(
                              backgroundColor: DughryColors.royalNavySurface,
                              backgroundImage: snapshot.data == null
                                  ? null
                                  : NetworkImage(snapshot.data!),
                              child: snapshot.data == null
                                  ? const Icon(Icons.person_outline, color: DughryColors.silverBright)
                                  : null,
                            ),
                          ),
                          title: Text('${customer['full_name'] ?? 'بدون اسم'}',
                            style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
                          subtitle: Text(
                            '${customer['phone'] ?? ''} • ${customer['governorate_ar'] ?? ''} - ${customer['center_ar'] ?? ''}\\nالحالة: ${customer['account_status'] == 'suspended' ? 'موقوف مؤقتًا' : 'نشط'}',
                            style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                          trailing: IconButton(
                            tooltip: customer['account_status'] == 'suspended' ? 'إعادة تفعيل الحساب' : 'إيقاف الحساب مؤقتًا',
                            onPressed: _loadingCustomers ? null : () => _setCustomerStatus(customer),
                            icon: Icon(
                              customer['account_status'] == 'suspended' ? Icons.lock_open_rounded : Icons.block_rounded,
                              color: customer['account_status'] == 'suspended' ? const Color(0xFF8FE0B8) : Colors.orangeAccent),
                          ),
                        )),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _adminSectionTitle('طلبات العملاء ومتابعتها'),
                  Card(
                    color: DughryColors.royalNavyCard,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('عمولة دوجري المحصلة: ${confirmedCommission.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 4),
                        Text('عمولة متوقعة على الطلبات المعتمدة غير المدفوعة: ${pendingCommission.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                        const SizedBox(height: 4),
                        const Text('لا تُحسب العمولة المحصلة إلا بعد تسجيل التسليم وتأكيد الدفع.',
                          style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
                      ]),
                    ),
                  ),
                  if (orders.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('لا توجد طلبات مسجلة على خادم دوجري حتى الآن.',
                        style: TextStyle(color: DughryColors.textSecondary)),
                    ),
                  ...orders.map((order) => Card(
                    color: DughryColors.royalNavyCard,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text('طلب ${order.orderId}',
                            style: const TextStyle(color: DughryColors.silverBright,
                              fontWeight: FontWeight.w900))),
                          Text('${order.totalAmount.toStringAsFixed(2)} ج.م',
                            style: const TextStyle(color: DughryColors.goldBright,
                              fontWeight: FontWeight.w900)),
                        ]),
                        const SizedBox(height: 6),
                        Text('العميل: ${order.customerFullName.isEmpty ? 'طلب قديم' : order.customerFullName} • ${order.customerPhone}\nالعنوان: ${order.addressText}\n${order.summaryText}\nالمحافظة: ${order.governorateAr}\nمراجعة الإدارة (للعرض فقط): ${order.adminApprovalStatus == 'approved' ? 'مقبول' : order.adminApprovalStatus == 'rejected' ? 'مرفوض' : 'غير محسوم'}\nقبول مؤدي الخدمة: ${order.providerConfirmationStatus == 'confirmed' ? 'قبل الطلب' : order.providerConfirmationStatus == 'declined' ? 'اعتذر عن الطلب' : 'بانتظار رد مؤدي الخدمة'}\nالتجهيز: ${order.preparationStatus}\nالتسليم: ${order.deliveryStatus}\nالدفع: ${order.paymentStatus}\nتأكيد العميل للدفع: ${order.customerPaidAt == null ? 'لم يؤكد' : 'مؤكد'} • تأكيد مؤدي الخدمة للتحصيل: ${order.merchantPaidAt == null ? 'لم يؤكد' : 'مؤكد'}\nحالة استلام العميل: ${order.customerReceivedAt == null ? 'لم يؤكد' : 'مؤكد'}\nالحالة: ${order.statusText}',
                          style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11, height: 1.5)),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => _editOrderCommission(order),
                            icon: const Icon(Icons.percent_rounded),
                            label: const Text('تحديد نسبة دوجري'),
                          ),
                        ),
                        Text('نسبة دوجري: ${order.commissionRate.toStringAsFixed(2)}% • المستحق: ${order.commissionAmount.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800)),
                      ]),
                    ),
                  )),
                  const SizedBox(height: 18),
                  _adminSectionTitle('إدارة المحافظات — فتح وإغلاق'),
                  ...DughryLocationStore.governorates.map((gov) => SwitchListTile(
                    dense: true,
                    activeColor: DughryColors.goldBright,
                    title: Text(gov.nameAr,
                      style: const TextStyle(color: DughryColors.textLight, fontSize: 12)),
                    subtitle: Text(DughryLocationStore.governorateAvailabilityLabel(gov),
                      style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
                    value: DughryLocationStore.isGovernorateAvailable(gov),
                    onChanged: (value) async {
                      await DughryLocationStore.setGovernorateAvailability(gov.id, value);
                      if (mounted) setState(() {});
                    },
                  )),
                  const SizedBox(height: 10),
                  _adminSectionTitle('إدارة المراكز والمدن'),
                  DropdownButtonFormField<String>(
                    value: _areaGovId,
                    dropdownColor: DughryColors.royalNavyCard,
                    decoration: const InputDecoration(
                      labelText: 'اختر المحافظة',
                      filled: true, fillColor: DughryColors.royalNavyCard),
                    items: DughryLocationStore.governorates.map((gov) =>
                      DropdownMenuItem(value: gov.id, child: Text(gov.nameAr))).toList(),
                    onChanged: (value) {
                      if (value != null) setState(() {
                        _areaGovId = value;
                        _areaSearchController.clear();
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _areaSearchController,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(color: DughryColors.textLight, fontSize: 12),
                    decoration: InputDecoration(
                      hintText: 'ابحث عن مركز أو مدينة',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: query.isEmpty ? null : IconButton(
                        onPressed: () { _areaSearchController.clear(); setState(() {}); },
                        icon: const Icon(Icons.close, size: 18)),
                      filled: true, fillColor: DughryColors.royalNavyCard),
                  ),
                  Text('عدد الاختيارات: ${centers.length}',
                    style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
                  if (filteredCenters.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('لا توجد مراكز مسجلة لهذه المحافظة.',
                        style: TextStyle(color: DughryColors.textSecondary)),
                    ),
                  ...filteredCenters.map((center) => SwitchListTile(
                    dense: true,
                    activeColor: DughryColors.goldBright,
                    title: Text(center, style: const TextStyle(
                      color: DughryColors.textLight, fontSize: 12)),
                    subtitle: Text(
                      DughryLocationStore.isCenterAvailable(_areaGovId, center)
                          ? 'متاح للعملاء' : 'مغلق / قريباً',
                      style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
                    value: DughryLocationStore.isCenterAvailable(_areaGovId, center),
                    onChanged: (enabled) async {
                      await DughryLocationStore.setCenterAvailability(_areaGovId, center, enabled);
                      if (mounted) setState(() {});
                    },
                  )),
                  const SizedBox(height: 18),
                  _adminSectionTitle('دليل مقدمي الخدمة وإدارة الحسابات'),
                  TextField(
                    controller: _providerSearchController,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(color: DughryColors.textLight),
                    decoration: const InputDecoration(
                      hintText: 'ابحث باسم مقدم الخدمة أو رقم الهاتف',
                      prefixIcon: Icon(Icons.search),
                      filled: true, fillColor: DughryColors.royalNavyCard,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _providerTypeFilter,
                    dropdownColor: DughryColors.royalNavyCard,
                    decoration: const InputDecoration(labelText: 'نوع مقدم الخدمة', filled: true, fillColor: DughryColors.royalNavyCard),
                    items: [
                      const DropdownMenuItem(value: 'all', child: Text('كل الأنواع')),
                      ...UserRoleType.registrationOptions.where((role) => role.isProvider).map((role) => DropdownMenuItem(value: role.name, child: Text(role.labelAr))),
                    ],
                    onChanged: (value) => setState(() => _providerTypeFilter = value ?? 'all'),
                  ),
                  const SizedBox(height: 10),
                  _adminSectionTitle('طلبات انضمام مقدمي الخدمات'),
                  Text('مقدمو الخدمات: $providersCount • الفنيون: $technicians • الأطباء: $doctors',
                    style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                  if (pending.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('لا توجد طلبات انضمام معلقة حالياً.',
                        style: TextStyle(color: DughryColors.textSecondary)),
                    ),
                  ...pending.where(matchesProvider).map((record) => Card(
                    color: DughryColors.royalNavyCard,
                    child: ListTile(
                      onTap: () => _reviewApplicant(record),
                      title: Text(record.fullName, style: const TextStyle(
                        color: DughryColors.silverBright, fontWeight: FontWeight.bold)),
                      subtitle: Text('${record.role.labelAr} • ${record.phone}\n${record.governorateAr} • ${record.addressOrCenter}',
                        style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                      isThreeLine: true,
                      trailing: const Icon(Icons.visibility_rounded, color: DughryColors.goldBright),
                    ),
                  )),
                  _adminSectionTitle('الحسابات النشطة'),
                  ...records.where((r) => r.status == RegistrationStatus.active && matchesProvider(r)).map((record) => Card(
                    color: DughryColors.royalNavyCard,
                    child: ListTile(
                      title: Text(record.fullName, style: const TextStyle(
                        color: DughryColors.silverBright, fontWeight: FontWeight.bold)),
                      subtitle: Text('${record.role.labelAr} • ${record.phone}\n${record.governorateAr} • ${record.addressOrCenter}',
                        style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                      isThreeLine: true,
                      trailing: Wrap(children: [
                        TextButton(
                          onPressed: () async {
                            try {
                              await DughryPortalStore.updateRemoteStatus(
                                record.id, RegistrationStatus.hidden);
                              if (mounted) setState(() {});
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('تم إيقاف الحساب على الخادم.')),
                              );
                            } catch (_) {
                              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('تعذر إيقاف الحساب على الخادم.')),
                              );
                            }
                          },
                          child: const Text('حجب عن العملاء', style: TextStyle(color: Colors.orangeAccent))),
                        IconButton(
                          tooltip: 'تعديل بيانات مقدم الخدمة',
                          onPressed: () => _editProvider(record),
                          icon: const Icon(Icons.edit_outlined, color: DughryColors.goldBright),
                        ),
                      ]),
                    ),
                  )),
                  _adminSectionTitle('الحسابات الموقوفة'),
                  ...records.where((r) => r.status == RegistrationStatus.suspended && matchesProvider(r)).map((record) => Card(
                    color: DughryColors.royalNavyCard,
                    child: ListTile(
                      title: Text(record.fullName, style: const TextStyle(
                        color: DughryColors.silverBright, fontWeight: FontWeight.bold)),
                      subtitle: Text('${record.role.labelAr} • ${record.phone}\n${record.governorateAr} • ${record.addressOrCenter}',
                        style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                      isThreeLine: true,
                      trailing: Wrap(children: [
                        TextButton(
                          onPressed: () async {
                            try {
                              await DughryPortalStore.updateRemoteStatus(
                                record.id, RegistrationStatus.active);
                              if (mounted) setState(() {});
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('تمت إعادة التفعيل على الخادم.')),
                              );
                            } catch (_) {
                              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('تعذر إعادة تفعيل الحساب على الخادم.')),
                              );
                            }
                          },
                          child: const Text('إعادة تفعيل', style: TextStyle(color: Color(0xFF8FE0B8)))),
                        IconButton(
                          tooltip: 'تعديل بيانات مقدم الخدمة',
                          onPressed: () => _editProvider(record),
                          icon: const Icon(Icons.edit_outlined, color: DughryColors.goldBright),
                        ),
                      ]),
                    ),
                  )),
                  _adminSectionTitle('مقدمو الخدمة المحجوبون'),
                  ...records.where((r) => r.status == RegistrationStatus.hidden && matchesProvider(r)).map((record) => Card(
                    color: DughryColors.royalNavyCard,
                    child: ListTile(
                      title: Text(record.fullName, style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.bold)),
                      subtitle: Text('${record.role.labelAr} • ${record.phone}\n${record.governorateAr} • ${record.addressOrCenter}', style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                      isThreeLine: true,
                      trailing: Wrap(
                        spacing: 2,
                        children: [
                          TextButton.icon(
                            onPressed: () async {
                              try {
                                await DughryPortalStore.updateRemoteStatus(record.id, RegistrationStatus.active);
                                if (mounted) setState(() {});
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تمت إعادة مقدم الخدمة للظهور أمام العملاء.')));
                              } catch (error) {
                                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذرت إعادة الظهور: $error')));
                              }
                            },
                            icon: const Icon(Icons.visibility_outlined, color: Color(0xFF8FE0B8)),
                            label: const Text('إعادة الظهور'),
                          ),
                          IconButton(
                            tooltip: 'تعديل بيانات مقدم الخدمة',
                            onPressed: () => _editProvider(record),
                            icon: const Icon(Icons.edit_outlined, color: DughryColors.goldBright),
                          ),
                          IconButton(
                            tooltip: 'حذف نهائي',
                            onPressed: () => _deleteProvider(record),
                            icon: const Icon(Icons.delete_forever_rounded, color: Colors.redAccent),
                          ),
                        ],
                      ),
                    ),
                  )),
                  const SizedBox(height: 22),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _adminSectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 4),
    child: Text(title, style: const TextStyle(
      color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 14)),
  );

  Widget _adminMetric(String title, String value, {VoidCallback? onTap}) => Expanded(
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
          decoration: BoxDecoration(
            color: DughryColors.royalNavyCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: DughryColors.borderSubtle)),
          child: Column(children: [
            Text(value, style: const TextStyle(color: DughryColors.goldBright,
              fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(title, textAlign: TextAlign.center,
              style: const TextStyle(color: DughryColors.textSecondary, fontSize: 9)),
            if (onTap != null)
              const Padding(
                padding: EdgeInsets.only(top: 3),
                child: Icon(Icons.touch_app_rounded, size: 12, color: DughryColors.silverMuted),
              ),
          ]),
        ),
      ),
    ),
  );
}
