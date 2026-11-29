part of dughry;

class RoleDashboardScreen extends StatefulWidget {
  final UserRoleType initialRole;
  final VoidCallback? onLocationUpdated;

  const RoleDashboardScreen({
    super.key,
    required this.initialRole,
    required this.onLocationUpdated,
  });

  @override
  State<RoleDashboardScreen> createState() => _RoleDashboardScreenState();
}

class _RoleDashboardScreenState extends State<RoleDashboardScreen> {
  late UserRoleType _activeRole;
  int _bottomNavIndex = 0;
  String? _selectedCategoryFilterId;
  @override
  void initState() {
    super.initState();
    _activeRole = widget.initialRole;
  }

  Widget _buildCurrentTabBody(GovernorateItem gov) {
    switch (_bottomNavIndex) {
      case 0:
        return _HomeTabView(
          gov: gov,
          selectedCategoryId: _selectedCategoryFilterId,
          onSelectCategory: (catId) {
            setState(() {
              _selectedCategoryFilterId = catId;
              _bottomNavIndex = 1;
            });
          },
          onOpenAccount: () => setState(() => _bottomNavIndex = 4),
          onAddToCart: (prod) {
            DughryAppStateStore.addToCart(prod);
            setState(() {});
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: DughryColors.royalNavyCard,
                content: Text(
                  'تمت إضافة ${prod.nameAr} إلى السلة',
                  style: const TextStyle(color: DughryColors.textLight),
                ),
              ),
            );
          },
        );
      case 1:
        if (_selectedCategoryFilterId != null) {
          return _CatalogResultsTabView(
            categoryId: _selectedCategoryFilterId!,
            onClear: () => setState(() => _selectedCategoryFilterId = null),
            onAddToCart: (product) {
              DughryAppStateStore.addToCart(product);
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: DughryColors.royalNavyCard,
                  content: Text(
                    'تمت إضافة ${product.nameAr} إلى السلة',
                    style: const TextStyle(color: DughryColors.textLight),
                  ),
                ),
              );
            },
          );
        }
        return _CategoriesTabView(
          selectedCategoryId: _selectedCategoryFilterId,
          onPickCategory: (catId) {
            setState(() {
              _selectedCategoryFilterId = catId;
              _bottomNavIndex = 1;
            });
          },
        );
      case 2:
        return _CartTabView(
          locationLabel: DughryLocationStore.currentAddress.isNotEmpty
              ? DughryLocationStore.currentAddress
              : '${gov.nameAr} - ${DughryLocationStore.selectedCenter}',
          onChanged: () => setState(() {}),
          onOrderPlaced: () => setState(() => _bottomNavIndex = 3),
        );
      case 3:
        return const _OrdersTabView();
      case 4:
      default:
        return _AccountAndAdminTabView(
          activeRole: _activeRole,
          onRoleChanged: (newRole) => setState(() => _activeRole = newRole),
          onRefresh: () => setState(() {}),
        );
    }
  }

  Widget _buildBottomNavItem(
    int index,
    IconData icon,
    String label, {
    bool showCartBadge = false,
  }) {
    final selected = _bottomNavIndex == index;
    final iconColor = selected ? DughryColors.goldBright : DughryColors.silverMuted;
    Widget iconWidget = Icon(icon, color: iconColor, size: 23);
    if (showCartBadge) {
      iconWidget = Badge(
        isLabelVisible: DughryAppStateStore.totalCartCount > 0,
        label: Text('${DughryAppStateStore.totalCartCount}'),
        child: iconWidget,
      );
    }
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              FocusManager.instance.primaryFocus?.unfocus();
              setState(() => _bottomNavIndex = index);
            },
            child: SizedBox(
              height: 66,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  iconWidget,
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: iconColor,
                      fontSize: selected ? 11 : 10,
                      fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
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

  @override
  Widget build(BuildContext context) {
    final gov = DughryLocationStore.currentGovernorate;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: DughryColors.royalNavyDeep,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(
            Icons.arrow_forward_rounded,
            color: DughryColors.silverBright,
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'دوجري | ${_activeRole.labelAr}',
              style: const TextStyle(
                color: DughryColors.textLight,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${gov.nameAr} - ${DughryLocationStore.selectedCenter}',
              style: const TextStyle(
                color: DughryColors.silverBright,
                fontSize: 12,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'تغيير المحافظة والمنطقة',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: DughryColors.royalNavyMid,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                ),
                builder: (_) => _GovernorateGpsSheet(
                  onLocationChanged: () {
                    setState(() {});
                    widget.onLocationUpdated?.call();
                  },
                ),
              );
            },
            icon: const Icon(
              Icons.location_on_rounded,
              color: DughryColors.silverPrimary,
            ),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: DughryColors.royalBackgroundGradient,
        ),
        child: _buildCurrentTabBody(gov),
      ),
      floatingActionButton: _bottomNavIndex == 0
          ? FloatingActionButton.extended(
              heroTag: 'dughry-gold-admin-entry',
              onPressed: () {
                setState(() {
                  _activeRole = UserRoleType.admin;
                  _bottomNavIndex = 4;
                });
              },
              backgroundColor: DughryColors.goldBright,
              foregroundColor: DughryColors.royalNavyDeep,
              icon: const Icon(Icons.admin_panel_settings_rounded),
              label: const Text(
                'الإدارة',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          height: 66,
          decoration: const BoxDecoration(
            color: DughryColors.royalNavyDeep,
            border: Border(
              top: BorderSide(color: Color(0x557F9BB8), width: 0.8),
            ),
          ),
          child: Row(
            children: [
              _buildBottomNavItem(0, Icons.home_rounded, 'الرئيسية'),
              _buildBottomNavItem(1, Icons.grid_view_rounded, 'الأقسام'),
              _buildBottomNavItem(2, Icons.shopping_bag_rounded, 'السلة', showCartBadge: true),
              _buildBottomNavItem(3, Icons.receipt_long_rounded, 'طلباتي'),
              _buildBottomNavItem(4, Icons.person_outline_rounded, 'حسابي'),
            ],
          ),
        ),
      ),
    );
  }
}class _HomeTabView extends StatefulWidget {
  final GovernorateItem gov;
  final String? selectedCategoryId;
  final ValueChanged<String> onSelectCategory;
  final ValueChanged<DughryCatalogProduct> onAddToCart;
  final VoidCallback onOpenAccount;

  const _HomeTabView({
    required this.gov,
    required this.selectedCategoryId,
    required this.onSelectCategory,
    required this.onAddToCart,
    required this.onOpenAccount,
  });

  @override
  State<_HomeTabView> createState() => _HomeTabViewState();
}

class _HomeTabViewState extends State<_HomeTabView> {
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final areaAvailable = DughryLocationStore.isCurrentAreaAvailable;
    final profilePath = DughryPortalStore.latestActiveSession?.profileImagePath;
    final hasProfileImage = profilePath != null && File(profilePath).existsSync();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          height: (MediaQuery.sizeOf(context).width - 32) / 3.03,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: DughryColors.silverPrimary.withValues(alpha: 0.72),
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x44000000),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _DughryReferenceImage(
                assetPath: 'assets/images/ref_header_clean.b64',
                fit: BoxFit.fill,
              ),
              // إخفاء الشعار الكبير المطبوع داخل الخلفية واستبداله بشعار أقصر.
              Positioned(
                top: 0,
                left: 70,
                right: 70,
                height: 47,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF061A35), Color(0xFF082044)],
                    ),
                  ),
                  child: Center(
                    child: SizedBox(
                      width: 170,
                      height: 43,
                      child: _DughryReferenceImage(
                        assetPath: 'assets/images/ref_logo.b64',
                        fit: BoxFit.fill,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 9,
                top: 8,
                child: Material(
                  color: DughryColors.royalNavyDeep,
                  shape: const CircleBorder(
                    side: BorderSide(color: DughryColors.goldBright, width: 1.5),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: widget.onOpenAccount,
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: CircleAvatar(
                        backgroundColor: DughryColors.royalNavyDeep,
                        backgroundImage: hasProfileImage
                            ? FileImage(File(profilePath))
                            : null,
                        child: hasProfileImage
                            ? null
                            : const Icon(
                                Icons.person_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 9,
                top: 7,
                child: Material(
                  color: DughryColors.royalNavyDeep,
                  shape: const CircleBorder(
                    side: BorderSide(color: DughryColors.goldBright, width: 1.2),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () {
                      final userId = DughryPortalStore.latestActiveSession?.id ??
                          DughryPortalStore.latestCustomerSession?.id ??
                          'customer-local';
                      Navigator.push(context, MaterialPageRoute(
                        builder: (_) => DughryNotificationsScreen(userId: userId),
                      ));
                    },
                    child: const SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(
                        Icons.notifications_active_rounded,
                        color: DughryColors.goldBright,
                        size: 23,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [DughryColors.royalNavyCard, DughryColors.royalNavyDeep],
            ),
            border: Border.all(color: DughryColors.silverPrimary.withValues(alpha: 0.42)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: TextField(
            textDirection: TextDirection.rtl,
            controller: _searchController,
            onChanged: (value) => setState(() => _searchQuery = value),
            decoration: InputDecoration(
              hintText: 'ابحث عن منتج أو خدمة أو قسم...',
              hintStyle: const TextStyle(color: Color(0xFF755D3C), fontSize: 13),
              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF263B54)),
              suffixIcon: _searchQuery.isEmpty
                  ? const Icon(Icons.tune_rounded, color: Color(0xFF263B54), size: 20)
                  : IconButton(
                      tooltip: 'مسح البحث',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF263B54)),
                    ),
              filled: true,
              fillColor: const Color(0xFFEAD9B8),
              contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: Color(0xFFD6AD62), width: 1.5),
              ),
            ),
            style: const TextStyle(color: Color(0xFF172A42), fontSize: 14),
          ),
        ),
        const SizedBox(height: 17),
        const _DughryAdsCarousel(),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              colors: areaAvailable
                  ? [
                      const Color(0xFF173D3A),
                      DughryColors.royalNavyCard,
                    ]
                  : [
                      const Color(0xFF3A3020),
                      DughryColors.royalNavyCard,
                    ],
            ),
            border: Border.all(
              color: areaAvailable
                  ? const Color(0xFF75C9A4).withValues(alpha: 0.55)
                  : DughryColors.silverPrimary.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: DughryColors.silverPrimary.withValues(alpha: 0.13),
                ),
                child: Icon(
                  areaAvailable ? Icons.location_on_rounded : Icons.schedule_rounded,
                  color: areaAvailable ? const Color(0xFF8FE0B8) : DughryColors.silverBright,
                  size: 21,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      areaAvailable ? 'دوجري متاح في منطقتك' : 'دوجري قريباً في منطقتك',
                      style: const TextStyle(
                        color: DughryColors.silverBright,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.gov.nameAr} • ${DughryLocationStore.selectedCenter}',
                      style: const TextStyle(
                        color: DughryColors.textLight,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                areaAvailable ? Icons.verified_rounded : Icons.info_outline_rounded,
                color: areaAvailable ? const Color(0xFF8FE0B8) : DughryColors.silverPrimary,
                size: 22,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'أقسام دوجري السريعة',
          style: TextStyle(
            color: DughryColors.silverBright,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Builder(
          builder: (context) {
            const homeOrder = [
              'hotels',
              'doctor_booking',
              'transport',
              'home_tools',
              'technicians',
              'spare_parts',
              'electrical_appliances',
              'clothing',
              'restaurants',
              'open_market',
            ];
            final homeCategories = homeOrder
                .map((id) => DughryAppStateStore.categories.firstWhere(
                      (category) => category.id == id,
                    ))
                .where((category) => DughryAppStateStore.isCategoryAvailable(category.id))
                .toList();
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: homeCategories.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5,
                mainAxisSpacing: 9,
                crossAxisSpacing: 7,
                childAspectRatio: 0.76,
              ),
              itemBuilder: (_, index) {
                final cat = homeCategories[index];
                final isSelected = widget.selectedCategoryId == cat.id;
                return InkWell(
                  onTap: () => widget.onSelectCategory(cat.id),
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    padding: const EdgeInsets.fromLTRB(3, 7, 3, 7),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isSelected
                            ? [
                                DughryColors.royalNavySurface,
                                DughryColors.royalNavyDeep,
                              ]
                            : [
                                DughryColors.royalNavyCard,
                                DughryColors.royalNavyDeep,
                              ],
                      ),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: isSelected
                            ? DughryColors.silverBright
                            : DughryColors.silverPrimary.withValues(alpha: 0.42),
                        width: isSelected ? 1.35 : 0.9,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.20),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                        if (isSelected)
                          BoxShadow(
                            color: DughryColors.silverPrimary
                                .withValues(alpha: 0.13),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: 2,
                          right: 4,
                          child: Icon(
                            Icons.auto_awesome_rounded,
                            size: 10,
                            color: DughryColors.silverBright
                                .withValues(alpha: 0.48),
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _DughryFloatingCategoryImage(categoryId: cat.id),
                            const SizedBox(height: 7),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 1),
                              child: Text(
                                cat.titleAr,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: DughryColors.textLight,
                                  fontSize: 9.5,
                                  height: 1.18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: DughryColors.royalNavyCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: DughryColors.goldPrimary.withValues(alpha: 0.55)),
          ),
          child: const Row(
            children: [
              Icon(Icons.explore_rounded, color: DughryColors.goldBright, size: 28),
              SizedBox(width: 12),
              Expanded(child: Text(
                'اختار أي قسم لفتح صفحة النتائج الذكية حسب المحافظة والمنطقة.',
                style: TextStyle(color: DughryColors.textLight, fontSize: 12, height: 1.5),
              )),
            ],
          ),
        ),
      ],
    );
  }
}



class _CatalogResultsTabView extends StatefulWidget {
  final String categoryId;
  final VoidCallback onClear;
  final ValueChanged<DughryCatalogProduct> onAddToCart;
  const _CatalogResultsTabView({
    required this.categoryId,
    required this.onClear,
    required this.onAddToCart,
  });
  @override
  State<_CatalogResultsTabView> createState() => _CatalogResultsTabViewState();
}
class _CatalogResultsTabViewState extends State<_CatalogResultsTabView> {
  String? _governorateId;
  @override
  Widget build(BuildContext context) {
    final category = DughryAppStateStore.categories.firstWhere(
      (c) => c.id == widget.categoryId,
      orElse: () => DughryAppStateStore.categories.first,
    );
    final gov = DughryLocationStore.governorates.firstWhere(
      (g) => g.id == (_governorateId ?? DughryLocationStore.selectedGovernorateId),
      orElse: () => DughryLocationStore.currentGovernorate,
    );
    final products = DughryAppStateStore.sampleProducts.where((p) =>
      p.categoryId == widget.categoryId && p.governorateAr == gov.nameAr).toList();
    final isOpenMarket = widget.categoryId == 'open_market';
    final managedEntries = DughryCommerceStore.visibleInArea(
      gov.id, DughryLocationStore.selectedCenter,
    ).where((entry) =>
      entry.categoryId == widget.categoryId &&
      (isOpenMarket
          ? entry.kind == DughryEntryKind.openMarket
          : entry.kind != DughryEntryKind.openMarket)
    ).toList();
    final buyerId = DughryPortalStore.latestCustomerSession?.id ?? 'customer-local';
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        IconButton(onPressed: widget.onClear, icon: const Icon(Icons.arrow_forward_rounded, color: DughryColors.goldBright)),
        Expanded(child: Text(category.titleAr, style: const TextStyle(color: DughryColors.goldBright, fontSize: 20, fontWeight: FontWeight.w900))),
      ]),
      DropdownButtonFormField<String>(
        value: _governorateId ?? DughryLocationStore.selectedGovernorateId,
        dropdownColor: DughryColors.royalNavyCard,
        decoration: const InputDecoration(labelText: 'المحافظة', border: OutlineInputBorder()),
        items: DughryLocationStore.governorates.map((g) => DropdownMenuItem(value: g.id, child: Text(g.nameAr))).toList(),
        onChanged: (v) => setState(() => _governorateId = v),
      ),
      const SizedBox(height: 12),
      Text('النتائج في ${gov.nameAr} — ${DughryLocationStore.selectedCenter}', style: const TextStyle(color: DughryColors.textSecondary, fontSize: 12)),
      if (isOpenMarket) ...[
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => DughryMyContentScreen(
              ownerId: buyerId,
              kind: DughryEntryKind.openMarket,
            ),
          )).then((_) { if (mounted) setState(() {}); }),
          icon: const Icon(Icons.add_a_photo_rounded),
          label: const Text('اعرض حاجة للبيع في السوق المفتوح'),
        ),
        TextButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => DughryManagedOrdersScreen(userId: buyerId, sellerMode: false),
          )),
          icon: const Icon(Icons.receipt_long_rounded),
          label: const Text('متابعة طلبات الشراء الخاصة بي'),
        ),
      ],
      const SizedBox(height: 12),
      if (products.isEmpty && managedEntries.isEmpty) Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: DughryColors.royalNavyCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: DughryColors.goldMuted)),
        child: const Column(children: [
          Icon(Icons.search_off_rounded, color: DughryColors.goldBright, size: 36),
          SizedBox(height: 10),
          Text('لا توجد نتائج مسجلة في هذه المنطقة حالياً', textAlign: TextAlign.center, style: TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
          SizedBox(height: 5),
          Text('يمكنك تغيير المحافظة أو الرجوع لاختيار قسم آخر.', textAlign: TextAlign.center, style: TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
        ]),
      ),
      ...managedEntries.map((entry) => Card(
        color: DughryColors.royalNavyCard,
        child: ListTile(
          leading: entry.imagePaths.isNotEmpty && File(entry.imagePaths.first).existsSync()
              ? Image.file(File(entry.imagePaths.first), width: 54, height: 54, fit: BoxFit.cover)
              : const Icon(Icons.sell_rounded, color: DughryColors.goldBright),
          title: Text(entry.title, style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
          subtitle: Text(entry.description + ' • ' + entry.areaName, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text((entry.offerPrice ?? entry.price).toStringAsFixed(0) + ' ج.م',
                style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
            TextButton(
              onPressed: () async {
                final order = await DughryCommerceStore.requestPurchase(entry, buyerId);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(order == null ? 'تعذر إرسال طلب الشراء' : 'تم تسجيل طلب الشراء التجريبي ' + order.id),
                ));
                setState(() {});
              },
              child: Text(isOpenMarket ? 'اطلب الشراء' : 'اطلب الخدمة / المنتج'),
            ),
          ]),
        ),
      )),
      ...products.map((p) => Card(
        color: DughryColors.royalNavyCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: DughryColors.goldPrimary.withValues(alpha: .5))),
        child: ListTile(
          leading: CircleAvatar(backgroundColor: DughryColors.royalNavySurface, child: Icon(p.icon, color: DughryColors.goldBright)),
          title: Text(p.nameAr, style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
          subtitle: Text('${p.categoryTitleAr} • ${p.governorateAr}', style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${p.price.toStringAsFixed(0)} ج.م',
                style: const TextStyle(
                  color: DughryColors.goldBright,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'إضافة إلى السلة',
                onPressed: () => widget.onAddToCart(p),
                icon: const Icon(
                  Icons.add_shopping_cart_rounded,
                  color: DughryColors.goldBright,
                ),
              ),
            ],
          ),
        ),
      )),
    ]);
  }
}

class _DughryAdsCarousel extends StatefulWidget {
  const _DughryAdsCarousel();

  @override
  State<_DughryAdsCarousel> createState() => _DughryAdsCarouselState();
}

class _DughryAdsCarouselState extends State<_DughryAdsCarousel> {
  final PageController _pageController =
      PageController(viewportFraction: 0.94);
  Timer? _rotationTimer;
  int _activePage = 0;

  static const List<String> _titles = [
    'كل احتياجات بيتك في مكان واحد',
    'فنيين وخدمات تثق فيهم',
    'سوق دوجري المفتوح',
  ];

  static const List<Color> _colors = [
    Color(0xFF173F70),
    Color(0xFF155653),
    Color(0xFF493967),
  ];

  @override
  void initState() {
    super.initState();
    _rotationTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_pageController.hasClients) return;
      _activePage = (_activePage + 1) % _titles.length;
      _pageController.animateToPage(
        _activePage,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _rotationTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 600 / 186,
          child: PageView.builder(
            controller: _pageController,
            itemCount: _titles.length,
            onPageChanged: (page) => setState(() => _activePage = page),
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  padding: EdgeInsets.zero,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(23),
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        _colors[index],
                        DughryColors.royalNavyDeep,
                      ],
                    ),
                    border: Border.all(
                      color: DughryColors.silverPrimary.withValues(alpha: 0.72),
                      width: 1.15,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x26000000),
                        blurRadius: 15,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(child: _DughryReferenceImage(assetPath: 'assets/images/ref_ad.b64', fit: BoxFit.cover)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 9),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _titles.length,
            (index) => AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              width: _activePage == index ? 21 : 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: _activePage == index
                    ? DughryColors.silverPrimary
                    : DughryColors.silverMuted.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      ],
    );
  }


}

class AnimatedCategoryIcon extends StatefulWidget {
  final DughryCategoryItem category;
  final double size;
  final int phase;

  const AnimatedCategoryIcon({
    super.key,
    required this.category,
    required this.size,
    this.phase = 0,
  });

  @override
  State<AnimatedCategoryIcon> createState() => _AnimatedCategoryIconState();
}

class _AnimatedCategoryIconState extends State<AnimatedCategoryIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _floatOffset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 1550 + (widget.phase % 4) * 230),
    )..repeat(reverse: true);
    _floatOffset = Tween<double>(begin: -3.5, end: 3.5).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _floatOffset,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _floatOffset.value),
          child: child,
        );
      },
      child: Container(
        width: widget.size,
        height: widget.size,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              DughryColors.silverBright,
              DughryColors.silverPrimary,
              Color(0xFF8A929D),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: widget.category.accentColor.withValues(alpha: 0.22),
              blurRadius: 10,
              spreadRadius: 1,
            ),
            const BoxShadow(
              color: Color(0x44000000),
              blurRadius: 8,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white,
                const Color(0xFFF0F2F5),
                widget.category.accentColor.withValues(alpha: 0.10),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.92),
              width: 1,
            ),
          ),
          child: Center(
            child: Icon(
              widget.category.icon,
              color: widget.category.accentColor,
              size: widget.size * 0.44,
              shadows: const [
                Shadow(
                  color: Color(0x22000000),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoriesTabView extends StatelessWidget {
  final String? selectedCategoryId;
  final ValueChanged<String> onPickCategory;

  const _CategoriesTabView({
    required this.selectedCategoryId,
    required this.onPickCategory,
  });

  @override
  Widget build(BuildContext context) {
    final visibleCategories = DughryAppStateStore.categories
        .where((category) => DughryAppStateStore.isCategoryAvailable(category.id))
        .toList();
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.02,
      ),
      itemCount: visibleCategories.length,
      itemBuilder: (_, index) {
        final cat = visibleCategories[index];
        final isSelected = selectedCategoryId == cat.id;
        return InkWell(
          onTap: () => onPickCategory(cat.id),
          borderRadius: BorderRadius.circular(20),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: isSelected
                    ? [
                        const Color(0xFF294D70),
                        DughryColors.royalNavyCard,
                      ]
                    : [
                        DughryColors.royalNavyCard,
                        DughryColors.royalNavyDeep,
                      ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected
                    ? DughryColors.silverBright
                    : DughryColors.silverPrimary.withValues(alpha: 0.30),
                width: isSelected ? 1.5 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.16),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _DughryFloatingCategoryImage(categoryId: cat.id, size: 82),
                const SizedBox(height: 9),
                Text(
                  cat.titleAr,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected
                        ? DughryColors.silverBright
                        : DughryColors.textLight,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  cat.groupType,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: DughryColors.silverMuted,
                    fontSize: 10,
                  ),
                ),
                if (isSelected) ...[
                  const SizedBox(height: 5),
                  const Icon(
                    Icons.check_circle_rounded,
                    color: DughryColors.silverBright,
                    size: 16,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CartTabView extends StatelessWidget {
  final String locationLabel;
  final VoidCallback onChanged;
  final VoidCallback onOrderPlaced;

  const _CartTabView({
    required this.locationLabel,
    required this.onChanged,
    required this.onOrderPlaced,
  });

  @override
  Widget build(BuildContext context) {
    final items = DughryAppStateStore.cartItems;
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 94,
                height: 94,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: DughryColors.silverPrimary.withValues(alpha: 0.10),
                  border: Border.all(
                    color: DughryColors.silverPrimary.withValues(alpha: 0.35),
                  ),
                ),
                child: const Icon(
                  Icons.shopping_bag_outlined,
                  color: DughryColors.silverBright,
                  size: 45,
                ),
              ),
              const SizedBox(height: 17),
              const Text(
                'سلتك لسه فاضية',
                style: TextStyle(
                  color: DughryColors.silverBright,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'اختار المنتجات والخدمات اللي محتاجها من أقسام دوجري، وهتلاقيها هنا.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: DughryColors.textSecondary,
                  fontSize: 12,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final entry = items[i];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      Color(0xFF203F61),
                      DughryColors.royalNavyCard,
                      DughryColors.royalNavyDeep,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: DughryColors.silverPrimary.withValues(alpha: 0.42),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 11,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: DughryColors.silverPrimary.withValues(alpha: 0.13),
                        border: Border.all(
                          color: DughryColors.silverPrimary.withValues(alpha: 0.65),
                        ),
                      ),
                      child: const Icon(
                        Icons.shopping_bag_rounded,
                        color: DughryColors.silverBright,
                        size: 27,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.product.nameAr,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: DughryColors.textLight,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${entry.lineTotal.toStringAsFixed(0)} ج.م',
                            style: const TextStyle(
                              color: DughryColors.silverBright,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'الكمية: ${entry.quantity}',
                            style: const TextStyle(
                              color: DughryColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 7),
                    Column(
                      children: [
                        _cartQuantityButton(
                          icon: Icons.add_rounded,
                          color: DughryColors.successGreen,
                          onPressed: () {
                            DughryAppStateStore.addToCart(entry.product);
                            onChanged();
                          },
                        ),
                        const SizedBox(height: 7),
                        _cartQuantityButton(
                          icon: Icons.remove_rounded,
                          color: DughryColors.crimsonRed,
                          onPressed: () {
                            DughryAppStateStore.decrementOrRemove(entry.product.id);
                            onChanged();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 15, 18, 18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF203F61), DughryColors.royalNavyDeep],
            ),
            border: Border(
              top: BorderSide(
                color: DughryColors.silverPrimary.withValues(alpha: 0.48),
              ),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x44000000),
                blurRadius: 14,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'إجمالي السلة',
                    style: TextStyle(
                      color: DughryColors.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${DughryAppStateStore.cartSubtotal.toStringAsFixed(0)} ج.م',
                    style: const TextStyle(
                      color: DughryColors.silverBright,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  final created = DughryAppStateStore.checkoutCart(locationLabel);
                  if (created == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('تعذر إتمام الطلب: راجع محتويات السلة والمحافظة المختارة.'),
                      ),
                    );
                    return;
                  }
                  onChanged();
                  onOrderPlaced();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: DughryColors.royalNavySurface,
                      content: Text('تم حفظ الطلب ${created.orderId} على الجهاز كتجربة؛ لم يُرسل إلى متجر أو خادم.'),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: DughryColors.silverPrimary,
                  foregroundColor: DughryColors.royalNavyDeep,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text(
                  'إتمام الطلب الآن',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Widget _cartQuantityButton({
  required IconData icon,
  required Color color,
  required VoidCallback onPressed,
}) {
  return InkWell(
    onTap: onPressed,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      width: 31,
      height: 31,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.13),
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Icon(icon, color: color, size: 18),
    ),
  );
}

class _OrdersTabView extends StatelessWidget {
  const _OrdersTabView();

  @override
  Widget build(BuildContext context) {
    final orders = DughryAppStateStore.orders;
    if (orders.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 94,
                height: 94,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: DughryColors.silverPrimary.withValues(alpha: 0.10),
                  border: Border.all(
                    color: DughryColors.silverPrimary.withValues(alpha: 0.35),
                  ),
                ),
                child: const Icon(
                  Icons.receipt_long_outlined,
                  color: DughryColors.silverBright,
                  size: 43,
                ),
              ),
              const SizedBox(height: 17),
              const Text(
                'لسه مفيش طلبات',
                style: TextStyle(
                  color: DughryColors.silverBright,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'لما تعمل أول طلب من دوجري، هتقدر تتابع تفاصيله وحالته من هنا.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: DughryColors.textSecondary,
                  fontSize: 12,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      itemBuilder: (_, i) {
        final o = orders[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 13),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                Color(0xFF203F61),
                DughryColors.royalNavyCard,
                DughryColors.royalNavyDeep,
              ],
            ),
            borderRadius: BorderRadius.circular(19),
            border: Border.all(
              color: DughryColors.silverPrimary.withValues(alpha: 0.42),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.receipt_long_rounded,
                    color: DughryColors.silverBright,
                    size: 21,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'طلب #${o.orderId}',
                      style: const TextStyle(
                        color: DughryColors.textLight,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: DughryColors.silverPrimary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: DughryColors.silverPrimary.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Text(
                      o.statusText,
                      style: const TextStyle(
                        color: DughryColors.silverBright,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                o.summaryText,
                style: const TextStyle(
                  color: DughryColors.textLight,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                height: 1,
                color: DughryColors.silverPrimary.withValues(alpha: 0.22),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    color: DughryColors.silverPrimary,
                    size: 17,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      o.governorateAr,
                      style: const TextStyle(
                        color: DughryColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  Text(
                    '${o.totalAmount.toStringAsFixed(0)} ج.م',
                    style: const TextStyle(
                      color: DughryColors.silverBright,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AccountAndAdminTabView extends StatefulWidget {
  final UserRoleType activeRole;
  final ValueChanged<UserRoleType> onRoleChanged;
  final VoidCallback onRefresh;

  const _AccountAndAdminTabView({
    required this.activeRole,
    required this.onRoleChanged,
    required this.onRefresh,
  });

  @override
  State<_AccountAndAdminTabView> createState() => _AccountAndAdminTabViewState();
}

class _AccountAndAdminTabViewState extends State<_AccountAndAdminTabView> {
  UserRoleType _formRole = UserRoleType.customer;

  @override
  void initState() {
    super.initState();
    _formRole = widget.activeRole == UserRoleType.admin
        ? UserRoleType.customer
        : widget.activeRole;
  }

  @override
  Widget build(BuildContext context) {
    final isAdminMode = widget.activeRole == UserRoleType.admin;
    if (isAdminMode) return const _AdminPreviewPanel();
    final session = DughryPortalStore.latestActiveSession;
    final sessionMatchesRole = session != null &&
        session.role == _formRole &&
        session.status == RegistrationStatus.active;
    final customerSession = DughryPortalStore.latestCustomerSession;
    final customerId = customerSession?.id ?? 'customer-local';
    final customerAllowed = customerSession == null || customerSession.status == RegistrationStatus.active;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        OutlinedButton.icon(
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor: DughryColors.royalNavyDeep,
            builder: (_) => const _AdminPreviewPanel(),
          ),
          icon: const Icon(Icons.admin_panel_settings_rounded),
          label: const Text('معاينة لوحة الإدارة'),
          style: OutlinedButton.styleFrom(
            foregroundColor: DughryColors.goldBright,
            side: const BorderSide(color: DughryColors.goldPrimary),
            padding: const EdgeInsets.symmetric(vertical: 13),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                Color(0xFF203F61),
                DughryColors.royalNavyCard,
                DughryColors.royalNavyDeep,
              ],
            ),
            borderRadius: BorderRadius.circular(19),
            border: Border.all(
              color: DughryColors.silverPrimary.withValues(alpha: 0.42),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: DughryColors.silverPrimary.withValues(alpha: 0.14),
                      border: Border.all(
                        color: DughryColors.silverPrimary.withValues(alpha: 0.55),
                      ),
                    ),
                    child: const Icon(
                      Icons.manage_accounts_rounded,
                      color: DughryColors.silverBright,
                    ),
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'حسابك في دوجري',
                          style: TextStyle(
                            color: DughryColors.silverBright,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'اختار نوع الحساب المناسب ليك',
                          style: TextStyle(
                            color: DughryColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: UserRoleType.values
                    .where((r) => r != UserRoleType.admin)
                    .map((r) {
                  final selected = widget.activeRole == r;
                  return ChoiceChip(
                    label: Text(r.labelAr),
                    selected: selected,
                    onSelected: (_) {
                      widget.onRoleChanged(r);
                      setState(() => _formRole = r);
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (isAdminMode) ...[
          const SizedBox.shrink(),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: DughryColors.royalNavyCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: DughryColors.borderSubtle),
            ),
            child: const Text(
              'لوحة الإدارة محجوبة في هذه النسخة التجريبية. سيتم تفعيلها بعد ربط تسجيل دخول آمن وخادم لحفظ طلبات التجار والفنيين والأطباء.',
              style: TextStyle(color: DughryColors.textSecondary),
            ),
          ),
        ] else ...[
          DropdownButtonFormField<UserRoleType>(
            initialValue: _formRole,
            dropdownColor: DughryColors.royalNavyCard,
            decoration: const InputDecoration(
              labelText: 'نوع الحساب المطلوب تسجيله',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
            items: UserRoleType.values
                .where((r) => r != UserRoleType.admin)
                .map(
                  (r) => DropdownMenuItem(value: r, child: Text(r.labelAr)),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) setState(() => _formRole = val);
            },
          ),
          const SizedBox(height: 12),
          if (_formRole == UserRoleType.customer && customerAllowed)
            OutlinedButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => DughryMyContentScreen(
                  ownerId: customerId,
                  kind: DughryEntryKind.openMarket,
                ),
              )).then((_) { if (mounted) setState(() {}); }),
              icon: const Icon(Icons.storefront_rounded),
              label: const Text('إعلاناتي في سوق دوجري المفتوح'),
            ),
          if (_formRole == UserRoleType.customer && !customerAllowed)
            const ListTile(
              leading: Icon(Icons.block_rounded, color: DughryColors.crimsonRed),
              title: Text('هذا الحساب موقوف حالياً', style: TextStyle(color: DughryColors.crimsonRed)),
              subtitle: Text('تواصل مع إدارة دوجري لمراجعة حالة الحساب.'),
            ),
          if (_formRole == UserRoleType.merchant && sessionMatchesRole)
            OutlinedButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => DughryMyContentScreen(
                  ownerId: session.id,
                  kind: DughryEntryKind.merchantProduct,
                ),
              )).then((_) { if (mounted) setState(() {}); }),
              icon: const Icon(Icons.inventory_2_rounded),
              label: const Text('إدارة منتجات متجري'),
            ),
          if ((_formRole == UserRoleType.technician || _formRole == UserRoleType.doctor) && sessionMatchesRole)
            OutlinedButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => DughryMyContentScreen(
                  ownerId: session.id,
                  kind: DughryEntryKind.providerService,
                ),
              )).then((_) { if (mounted) setState(() {}); }),
              icon: const Icon(Icons.home_repair_service_rounded),
              label: const Text('إدارة خدماتي'),
            ),
          RoleRegistrationForm(
            role: _formRole,
            onSubmitted: () {
              widget.onRefresh();
              setState(() {});
            },
          ),
        ],
      ],
    );
  }
}

class _AdminPreviewPanel extends StatefulWidget {
  const _AdminPreviewPanel();

  @override
  State<_AdminPreviewPanel> createState() => _AdminPreviewPanelState();
}

class _AdminPreviewPanelState extends State<_AdminPreviewPanel> {
  String _selectedGovId = 'cairo';

  @override
  Widget build(BuildContext context) {
    final records = DughryPortalStore.records;
    final pending = records.where((r) => r.status == RegistrationStatus.pendingAdmin).toList();
    final merchants = records.where((r) => r.role == UserRoleType.merchant).length;
    final technicians = records.where((r) => r.role == UserRoleType.technician).length;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * .88,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  const Icon(Icons.admin_panel_settings_rounded, color: DughryColors.goldBright, size: 28),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('لوحة إدارة دوجري', style: TextStyle(color: DughryColors.silverBright, fontSize: 18, fontWeight: FontWeight.w900))),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFF493967).withValues(alpha: .35), borderRadius: BorderRadius.circular(12), border: Border.all(color: DughryColors.goldPrimary.withValues(alpha: .55))),
              child: const Text('معاينة تشغيلية محلية: الطلبات المعروضة محفوظة على هذا الجهاز فقط. يلزم ربط خادم ومصادقة مدير قبل اعتمادها كإدارة فعلية.', style: TextStyle(color: DughryColors.textLight, fontSize: 11, height: 1.5)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => const DughryAdminAccountsScreen(),
                )).then((_) { if (mounted) setState(() {}); }),
                icon: const Icon(Icons.manage_accounts_rounded),
                label: const Text('مراجعة الحسابات وإيقافها وإعادة تفعيلها'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => const DughryAdminCategoriesScreen(),
                )).then((_) { if (mounted) setState(() {}); }),
                icon: const Icon(Icons.category_rounded),
                label: const Text('إدارة الأقسام وإضافة أقسام جديدة'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => const DughryAdminContentReviewScreen(),
                )).then((_) { if (mounted) setState(() {}); }),
                icon: const Icon(Icons.fact_check_rounded),
                label: const Text('مراجعة المنتجات والخدمات وإعلانات السوق'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  _adminMetric('طلبات المراجعة', '${pending.length}'),
                  const SizedBox(width: 8),
                  _adminMetric('التجار', '${merchants}'),
                  const SizedBox(width: 8),
                  _adminMetric('الفنيون', '${technicians}'),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Align(alignment: Alignment.centerRight, child: Text('إدارة المحافظات — فتح وإغلاق', style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 14))),
            ),
            SizedBox(
              height: 150,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: DughryLocationStore.governorates.length,
                itemBuilder: (context, index) {
                  final gov = DughryLocationStore.governorates[index];
                  return SwitchListTile(
                    dense: true,
                    activeColor: DughryColors.goldBright,
                    title: Text(gov.nameAr, style: const TextStyle(color: DughryColors.textLight, fontSize: 12)),
                    subtitle: Text(DughryLocationStore.isGovernorateAvailable(gov) ? 'متاحة للعملاء' : 'مغلقة / قريباً', style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
                    value: DughryLocationStore.isGovernorateAvailable(gov),
                    onChanged: (value) async {
                      await DughryLocationStore.setGovernorateAvailability(gov.id, value);
                      if (mounted) setState(() {});
                    },
                  );
                },
              ),
            ),
            ExpansionTile(
              title: const Text('إدارة المدن والأحياء والمناطق', style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 13)),
              subtitle: const Text('قائمة أولية قابلة للتفعيل والإغلاق؛ يجري استكمال التقسيم الرسمي التفصيلي.', style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: DropdownButtonFormField<String>(
                    value: _selectedGovId,
                    decoration: const InputDecoration(labelText: 'اختر المحافظة'),
                    items: DughryLocationStore.governorates.map((g) =>
                      DropdownMenuItem(value: g.id, child: Text(g.nameAr))).toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _selectedGovId = value);
                    },
                  ),
                ),
                SizedBox(
                  height: 145,
                  child: Builder(builder: (context) {
                    final areas = DughryLocationStore.majorCities[_selectedGovId] ?? <String>[];
                    if (areas.isEmpty) {
                      return const Center(child: Text('لا توجد مناطق مسجلة لهذه المحافظة بعد', style: TextStyle(color: DughryColors.textSecondary, fontSize: 11)));
                    }
                    return ListView.builder(
                      itemCount: areas.length,
                      itemBuilder: (context, index) {
                        final area = areas[index];
                        final enabled = DughryLocationStore.isAreaAvailable(_selectedGovId, area);
                        return SwitchListTile(
                          dense: true,
                          title: Text(area, style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
                          subtitle: Text(enabled ? 'متاحة' : 'قريباً / مغلقة', style: const TextStyle(color: DughryColors.textSecondary, fontSize: 9)),
                          value: enabled,
                          onChanged: (value) async {
                            await DughryLocationStore.setAreaAvailability(_selectedGovId, area, value);
                            if (mounted) setState(() {});
                          },
                        );
                      },
                    );
                  }),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Align(alignment: Alignment.centerRight, child: Text('طلبات الانضمام', style: TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.bold, fontSize: 15))),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: pending.isEmpty
                  ? const Center(child: Text('لا توجد طلبات جديدة للمراجعة حالياً', style: TextStyle(color: DughryColors.textSecondary)))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: pending.length,
                      itemBuilder: (context, index) {
                        final record = pending[index];
                        return Card(
                          color: DughryColors.royalNavyCard,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(record.fullName, style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 4),
                                Text('${record.role.labelAr} • ${record.phone}', style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                                Text('${record.governorateAr} • ${record.addressOrCenter}', style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(child: FilledButton(onPressed: () async { await DughryPortalStore.updateStatus(record.id, RegistrationStatus.active); if (mounted) setState(() {}); }, child: const Text('قبول'))),
                                    const SizedBox(width: 8),
                                    Expanded(child: OutlinedButton(onPressed: () async { await DughryPortalStore.updateStatus(record.id, RegistrationStatus.rejected); if (mounted) setState(() {}); }, child: const Text('رفض'))),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _adminMetric(String title, String value) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
      decoration: BoxDecoration(color: DughryColors.royalNavyCard, borderRadius: BorderRadius.circular(12), border: Border.all(color: DughryColors.borderSubtle)),
      child: Column(children: [
        Text(value, style: const TextStyle(color: DughryColors.goldBright, fontSize: 21, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(color: DughryColors.textSecondary, fontSize: 9)),
      ]),
    ),
  );
}

class _DughryFloatingCategoryImage extends StatefulWidget {
  final String categoryId;
  final double size;

  const _DughryFloatingCategoryImage({required this.categoryId, this.size = 49});

  @override
  State<_DughryFloatingCategoryImage> createState() =>
      _DughryFloatingCategoryImageState();
}

class _DughryFloatingCategoryImageState
    extends State<_DughryFloatingCategoryImage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _float;

  static const Map<String, int> _atlasIndexes = {
    'hotels': 0,
    'doctor_booking': 1,
    'transport': 2,
    'home_tools': 3,
    'technicians': 4,
    'spare_parts': 5,
    'electrical_appliances': 6,
    'clothing': 7,
    'restaurants': 8,
    'open_market': 9,
  };

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    )..repeat(reverse: true);
    _float = Tween<double>(begin: -2.0, end: 2.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final index = _atlasIndexes[widget.categoryId];
    if (index == null) {
      return SizedBox(width: widget.size, height: widget.size);
    }
    final crop = ClipRect(
      child: LayoutBuilder(
        builder: (context, constraints) {
          const sourceWidth = 48.0;
          const sourceHeight = 40.0;
          final scale = constraints.maxWidth / sourceWidth;
          return SizedBox(
            width: constraints.maxWidth,
            height: constraints.maxHeight,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  left: -(index % 5) * sourceWidth * scale,
                  top: -(153.5 + (index ~/ 5) * sourceHeight) * scale,
                  width: 240 * scale,
                  height: 233 * scale,
                  child: Image.asset(
                    'assets/images/home_visuals_atlas.webp',
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    final framed = widget.categoryId == 'doctor_booking'
        ? ClipOval(child: crop)
        : ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: crop,
          );

    return AnimatedBuilder(
      animation: _controller,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: framed,
      ),
      builder: (context, child) => Transform.translate(
        offset: Offset(0, _float.value),
        child: child,
      ),
    );
  }
}



class _DughryReferenceImage extends StatelessWidget {
  final String assetPath;
  final BoxFit fit;
  const _DughryReferenceImage({required this.assetPath, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: rootBundle.loadString(assetPath),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const ColoredBox(color: DughryColors.royalNavyDeep);
        }
        try {
          return Image.memory(
            base64Decode(snapshot.data!.trim()),
            fit: fit,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => const ColoredBox(color: DughryColors.royalNavyDeep),
          );
        } catch (_) {
          return const ColoredBox(color: DughryColors.royalNavyDeep);
        }
      },
    );
  }
}
