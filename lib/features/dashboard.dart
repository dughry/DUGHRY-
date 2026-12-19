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
    _activeRole = DughryPortalStore.isAdminAuthenticated
        ? UserRoleType.admin
        : widget.initialRole;
    _loadPublicProviders();
    _restoreProviderRoleFromServer();
    if (DughryCustomerAuthStore.isSignedIn) {
      unawaited(_refreshCustomerOrdersForBadge());
    }
  }

  Future<void> _restoreProviderRoleFromServer() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null || DughryPortalStore.isAdminAuthenticated) return;
    try {
      final applications = await dughrySupabase
          .from('registration_requests')
          .select('id,role,provider_type')
          .eq('user_id', user.id)
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .limit(20);
      for (final raw in applications as List) {
        final row = Map<String, dynamic>.from(raw as Map);
        String? categoryKey;
        if (row['provider_type'] == 'merchant' || row['role'] == 'merchant') {
          final directory = await dughrySupabase
              .from('provider_directory')
              .select('category_key')
              .eq('provider_id', row['id'] as String)
              .maybeSingle();
          categoryKey = directory?['category_key'] as String?;
        }
        final role = UserRoleType.fromProviderRecord(
          providerType: row['provider_type'] as String?,
          storedRole: row['role'] as String?,
          categoryKey: categoryKey,
        );
        if (role != null && role != UserRoleType.merchant) {
          if (mounted && !DughryPortalStore.isAdminAuthenticated) {
            setState(() => _activeRole = role);
          }
          return;
        }
      }
    } catch (error) {
      debugPrint('DUGHRY server provider role restore skipped: $error');
    }
  }

  Future<void> _refreshCustomerOrdersForBadge() async {
    if (!DughryCustomerAuthStore.isSignedIn) return;
    try {
      await DughryAppStateStore.refreshCustomerOrders();
      if (mounted) setState(() {});
    } catch (error) {
      debugPrint('DUGHRY customer order badge refresh skipped: $error');
    }
  }

  Future<void> _loadPublicProviders() async {
    // Do not download the full provider directory or catalogue at dashboard
    // startup. Category screens request only the providers they need.
    try {
      if (dughrySupabase.auth.currentUser != null ||
          dughryAdminSupabase.auth.currentUser != null) {
        await DughryNotificationStore.startRealtime();
      }
    } catch (error) {
      // Supabase may not be initialized in local preview/widget-test contexts.
      debugPrint('DUGHRY realtime startup skipped: $error');
    }
  }

  Future<void> _showAdminLoginDialog() async {
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    var isLoading = false;
    String? errorText;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: DughryColors.skyBackground,
          title: const Text(
            'دخول لوحة إدارة دوجري',
            style: TextStyle(color: DughryColors.inkText),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'سجّل الدخول بالبريد وكلمة المرور لحساب الإدارة المعتمد.',
                style: TextStyle(color: DughryColors.inkText),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                style: const TextStyle(color: DughryColors.inkText),
                decoration: const InputDecoration(
                  labelText: 'البريد الإلكتروني',
                  filled: true,
                  fillColor: DughryColors.beigeSurface,
                  labelStyle: TextStyle(color: DughryColors.inkText),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: DughryColors.beigeRaised),
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: DughryColors.goldPrimary, width: 1.5),
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: passwordController,
                obscureText: true,
                textDirection: TextDirection.ltr,
                style: const TextStyle(color: DughryColors.textLight),
                decoration: const InputDecoration(
                  labelText: 'كلمة المرور',
                  filled: true,
                  fillColor: DughryColors.royalNavySurface,
                  labelStyle: TextStyle(color: DughryColors.textSecondary),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: DughryColors.borderSubtle),
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: DughryColors.goldBright, width: 1.5),
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                ),
                onSubmitted: (_) async {
                  if (isLoading) return;
                  setDialogState(() { isLoading = true; errorText = null; });
                  try {
                    await DughryPortalStore.signInAdmin(
                      email: emailController.text,
                      password: passwordController.text,
                    );
                    if (dialogContext.mounted) Navigator.pop(dialogContext, 'admin');
                  } catch (error) {
                    setDialogState(() {
                      isLoading = false;
                      errorText = error.toString().replaceFirst('Exception: ', '');
                    });
                  }
                },
              ),
              if (errorText != null) ...[
                const SizedBox(height: 8),
                Text(errorText!, style: const TextStyle(color: DughryColors.crimsonRed)),
              ],
              const SizedBox(height: 8),
              TextButton(
                onPressed: isLoading ? null : () => Navigator.pop(dialogContext, 'preview'),
                child: const Text('فتح معاينة محلية فقط (بدون صلاحيات الخادم)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isLoading ? null : () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: isLoading ? null : () async {
                setDialogState(() { isLoading = true; errorText = null; });
                try {
                  await DughryPortalStore.signInAdmin(
                    email: emailController.text,
                    password: passwordController.text,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext, 'admin');
                } catch (error) {
                  setDialogState(() {
                    isLoading = false;
                    errorText = error.toString().replaceFirst('Exception: ', '');
                  });
                }
              },
              child: isLoading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('دخول آمن'),
            ),
          ],
        ),
      ),
    );
    emailController.dispose();
    passwordController.dispose();
    if (result == 'preview') {
      DughryPortalStore.signInAdminPreview('1234');
    }
    if ((result == 'admin' || result == 'preview') && mounted) {
      setState(() {
        _activeRole = UserRoleType.admin;
        _bottomNavIndex = 4;
      });
    }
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
          onAddToCart: (prod) async {
            await DughryAppStateStore.addToCart(prod);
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
        if (_selectedCategoryFilterId == 'open_market') {
          return const DughryMarketplaceTabView();
        }
        if (_selectedCategoryFilterId == 'transport') {
          return TransportBookingTabView(
            driverMode: _activeRole == UserRoleType.transportProvider,
            onClear: () => setState(() => _selectedCategoryFilterId = null),
          );
        }
        if (_selectedCategoryFilterId != null) {
          return _CatalogResultsTabView(
            categoryId: _selectedCategoryFilterId!,
            onClear: () => setState(() => _selectedCategoryFilterId = null),
            onAddToCart: (product) async {
              await DughryAppStateStore.addToCart(product);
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
          onRefresh: () {
            setState(() {});
            if (DughryCustomerAuthStore.isSignedIn) {
              unawaited(_refreshCustomerOrdersForBadge());
            }
          },
        );
    }
  }

  Widget _buildBottomNavItem(
    int index,
    IconData icon,
    String label, {
    bool showCartBadge = false,
    bool showOrdersBadge = false,
  }) {
    final selected = _bottomNavIndex == index;
    final iconColor = selected ? DughryColors.goldBright : Colors.white70;
    Widget iconWidget = Icon(icon, color: iconColor, size: 23);
    if (showCartBadge) {
      iconWidget = Badge(
        isLabelVisible: DughryAppStateStore.totalCartCount > 0,
        label: Text('${DughryAppStateStore.totalCartCount}'),
        child: iconWidget,
      );
    } else if (showOrdersBadge) {
      final pendingOrders = DughryAppStateStore.pendingCustomerOrderCount;
      iconWidget = Badge(
        isLabelVisible: pendingOrders > 0,
        label: Text('$pendingOrders'),
        backgroundColor: DughryColors.goldBright,
        textColor: DughryColors.royalNavyDeep,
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
              if (index == 3 && DughryCustomerAuthStore.isSignedIn) {
                unawaited(_refreshCustomerOrdersForBadge());
              }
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
    return Theme(
      data: _bottomNavIndex == 0 ? DughryColors.originalTheme : DughryColors.unifiedPageTheme,
      child: Scaffold(
      appBar: AppBar(
        backgroundColor: _bottomNavIndex == 0 ? DughryColors.royalNavyDeep : DughryColors.skyBackground,
        foregroundColor: _bottomNavIndex == 0 ? DughryColors.silverBright : DughryColors.inkText,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(
            Icons.arrow_forward_rounded,
            color: _bottomNavIndex == 0 ? DughryColors.silverBright : DughryColors.inkText,
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'دوجري | ${_activeRole.labelAr}',
              style: TextStyle(
                color: _bottomNavIndex == 0 ? DughryColors.textLight : DughryColors.inkText,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${gov.nameAr} - ${DughryLocationStore.selectedCenter}',
              style: TextStyle(
                color: _bottomNavIndex == 0 ? DughryColors.silverBright : DughryColors.royalNavyMid,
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
                backgroundColor: _bottomNavIndex == 0 ? DughryColors.royalNavyMid : DughryColors.skyBackground,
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
            icon: Icon(
              Icons.location_on_rounded,
              color: _bottomNavIndex == 0 ? DughryColors.silverPrimary : DughryColors.inkText,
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
              onPressed: _showAdminLoginDialog,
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
          decoration: BoxDecoration(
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
              _buildBottomNavItem(3, Icons.receipt_long_rounded, 'طلباتي', showOrdersBadge: true),
              _buildBottomNavItem(4, Icons.person_outline_rounded, 'حسابي'),
            ],
          ),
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
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }


  String _normalizeSearch(String value) {
    return value.toLowerCase()
        .replaceAll(RegExp(r'[ًٌٍَُِّْـ]'), '')
        .replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي').replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  Widget _buildSearchResults() {
    final query = _normalizeSearch(_searchQuery);
    final products = DughryAppStateStore.catalogProducts.where((p) =>
      _normalizeSearch('${p.nameAr} ${p.categoryTitleAr} ${p.governorateAr}').contains(query)).toList();
    final categories = DughryAppStateStore.categories.where((c) =>
      DughryAppStateStore.isCategoryVisible(c.id) &&
      _normalizeSearch('${c.titleAr} ${c.groupType}').contains(query)).toList();
    final listings = DughryMarketplaceStore.listings.where((item) =>
      item.status == MarketListingStatus.approved &&
      _normalizeSearch('${item.title} ${item.description} ${item.category} ${item.governorateAr}').contains(query)).toList();
    final providers = DughryPortalStore.publicProviders.where((r) =>
      _normalizeSearch('${r.fullName} ${r.role.labelAr} ${r.primaryDetail} ${r.governorateAr} ${r.addressOrCenter}').contains(query)).toList();

    final results = <Widget>[];
    for (final category in categories) {
      results.add(Card(
        color: DughryColors.royalNavyCard,
        elevation: 7,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: DughryColors.goldMuted.withValues(alpha: 0.35))),
        child: ListTile(
          leading: Icon(category.icon, color: DughryColors.goldBright),
          title: Text(category.titleAr, style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
          subtitle: Text('قسم • ${category.groupType}', style: const TextStyle(color: DughryColors.textSecondary)),
          trailing: const Icon(Icons.arrow_forward_ios_rounded, color: DughryColors.goldBright, size: 16),
          onTap: () => widget.onSelectCategory(category.id),
        ),
      ));
    }
    for (final product in products) {
      results.add(Card(
        color: DughryColors.royalNavyCard,
        elevation: 7,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: DughryColors.goldMuted.withValues(alpha: 0.35))),
        child: ListTile(
          leading: CircleAvatar(backgroundColor: DughryColors.royalNavySurface, child: Icon(product.icon, color: DughryColors.goldBright)),
          title: Text(product.nameAr, style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
          subtitle: Text('${product.categoryTitleAr} • ${product.governorateAr} • ${product.price.toStringAsFixed(0)} ج.م', style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 11)),
          trailing: IconButton(
            tooltip: 'إضافة إلى السلة',
            icon: const Icon(Icons.add_shopping_cart_rounded, color: DughryColors.goldBright),
            onPressed: () => widget.onAddToCart(product),
          ),
          onTap: () => widget.onSelectCategory(product.categoryId),
        ),
      ));
    }
    for (final item in listings) {
      results.add(Card(
        color: DughryColors.royalNavyCard,
        elevation: 7,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: DughryColors.goldMuted.withValues(alpha: 0.35))),
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.storefront_rounded)),
          title: Text(item.title, style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
          subtitle: Text('السوق المفتوح • ${item.category} • ${item.governorateAr} • ${item.price.toStringAsFixed(0)} ج.م', style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
          onTap: () => widget.onSelectCategory('open_market'),
        ),
      ));
    }
    for (final provider in providers) {
      results.add(Card(
        color: DughryColors.royalNavyCard,
        elevation: 7,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: DughryColors.goldMuted.withValues(alpha: 0.35))),
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.person_pin_circle_rounded)),
          title: Text(provider.fullName, style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
          subtitle: Text('${provider.role.labelAr} • ${provider.primaryDetail} • ${provider.governorateAr}', style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
        ),
      ));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
      children: [
        Row(children: [
          const Icon(Icons.search_rounded, color: DughryColors.goldBright),
          const SizedBox(width: 8),
          Expanded(child: Text('نتائج البحث عن: $_searchQuery', style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w900))),
          Text('${results.length}', style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 10),
        if (results.isEmpty)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Column(children: [
              Icon(Icons.search_off_rounded, color: DughryColors.goldBright, size: 42),
              SizedBox(height: 10),
              Text('لا توجد نتائج مطابقة حالياً', style: TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text('جرّب كلمة أخرى أو اكتب جزءاً من اسم المنتج أو الخدمة أو القسم.', textAlign: TextAlign.center, style: TextStyle(color: DughryColors.textSecondary, fontSize: 12)),
            ]),
          )
        else ...results,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_searchQuery.trim().isNotEmpty) return _buildSearchResults();
    final areaAvailable = DughryLocationStore.isCurrentAreaAvailable;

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
                      colors: [Color(0xFF123B32), Color(0xFF1B5144)],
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
                      child: FutureBuilder<String?>(
                        future: DughryCustomerAuthStore.profileImageUrl(),
                        builder: (context, snapshot) {
                          final imageUrl = snapshot.data;
                          return CircleAvatar(
                            backgroundColor: DughryColors.royalNavyDeep,
                            backgroundImage: imageUrl == null
                                ? null
                                : NetworkImage(imageUrl),
                            child: imageUrl == null
                                ? const Icon(
                                    Icons.person_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  )
                                : null,
                          );
                        },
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
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DughryNotificationsScreen(),
                      ),
                    ),
                    child: ValueListenableBuilder<List<DughryNotificationRecord>>(
                      valueListenable: DughryNotificationStore.items,
                      builder: (context, notifications, _) {
                        final unread = notifications.where((item) => !item.isRead).length;
                        return SizedBox(
                          width: 40,
                          height: 40,
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              const Icon(
                                Icons.notifications_active_rounded,
                                color: DughryColors.goldBright,
                                size: 23,
                              ),
                              if (unread > 0)
                                Positioned(
                                  top: -2,
                                  right: -4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                    decoration: const BoxDecoration(
                                      color: DughryColors.crimsonRed,
                                      borderRadius: BorderRadius.all(Radius.circular(9)),
                                    ),
                                    child: Text(
                                      unread > 99 ? '99+' : '$unread',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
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
              hintStyle: const TextStyle(color: Color(0xFF6B6658), fontSize: 13),
              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF1B3029)),
              suffixIcon: _searchQuery.isEmpty
                  ? const Icon(Icons.tune_rounded, color: Color(0xFF1B3029), size: 20)
                  : IconButton(
                      tooltip: 'مسح البحث',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF1B3029)),
                    ),
              filled: true,
              fillColor: const Color(0xFFFFFDF7),
              contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: Color(0xFFB99A62), width: 1.5),
              ),
            ),
            style: const TextStyle(color: Color(0xFF1B3029), fontSize: 14),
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
              'supermarkets',
              'open_market',
              'lawyers',
            ];
            final homeCategories = homeOrder
                .map((id) => DughryAppStateStore.categories.where((category) => category.id == id))
                .where((matches) => matches.isNotEmpty)
                .map((matches) => matches.first)
                .where((category) => DughryAppStateStore.isCategoryVisible(category.id))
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
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Colors.white, DughryColors.beigeSurface, DughryColors.beigeRaised],
                      ),
                      borderRadius: BorderRadius.circular(19),
                      border: Border.all(
                        color: isSelected ? DughryColors.goldPrimary : DughryColors.goldMuted.withValues(alpha: 0.38),
                        width: isSelected ? 1.6 : 1.0,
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
                                  color: DughryColors.inkText,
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



class _ProviderCatalogPage extends StatefulWidget {
  final ProviderDirectoryRecord provider;
  final String categoryId;
  final Future<void> Function(DughryCatalogProduct) onAddToCart;

  const _ProviderCatalogPage({
    required this.provider,
    required this.categoryId,
    required this.onAddToCart,
  });

  @override
  State<_ProviderCatalogPage> createState() => _ProviderCatalogPageState();
}

class _ProviderCatalogPageState extends State<_ProviderCatalogPage> {
  bool _loading = true;
  String? _error;
  List<DughryCatalogProduct> _items = [];

  @override
  void initState() {
    super.initState();
    _loadMenu();
  }

  Future<void> _loadMenu() async {
    if (mounted) setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await DughryAppStateStore.loadProviderCatalog(
        widget.provider,
        widget.categoryId,
      );
      if (mounted) setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() {
        _error = 'تعذر تحميل المنتجات حاليًا. تحقق من الاتصال وحاول مرة أخرى.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DughryColors.skyBackground,
      appBar: AppBar(
        backgroundColor: DughryColors.skyBackground,
        foregroundColor: DughryColors.goldBright,
        elevation: 5,
        shadowColor: Colors.black26,
        title: Text(widget.provider.fullName,
            style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.provider.primaryDetail,
                      style: const TextStyle(color: DughryColors.royalNavyMid)),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.provider.governorateAr} • ${widget.provider.addressOrCenter}',
                    style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 11),
                  ),
                  const SizedBox(height: 12),
                  const Text('المنتجات والخدمات المقدمة',
                      style: TextStyle(color: DughryColors.goldBright, fontSize: 17, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_rounded,
                            color: DughryColors.goldBright, size: 34),
                        const SizedBox(height: 10),
                        Text(_error!, textAlign: TextAlign.center,
                            style: const TextStyle(color: DughryColors.inkText)),
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: _loadMenu,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (_items.isEmpty)
              const Expanded(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'لا توجد منتجات أو خدمات منشورة لهذا النشاط في هذا القسم حتى الآن.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: DughryColors.inkText, height: 1.6),
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 9),
                  itemBuilder: (context, index) {
                    final product = _items[index];
                    return Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Colors.white, DughryColors.beigeSurface],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: DughryColors.goldMuted.withValues(alpha: 0.34)),
                        boxShadow: const [
                          BoxShadow(color: Color(0x1F172A42), blurRadius: 13, offset: Offset(0, 6)),
                          BoxShadow(color: Colors.white, blurRadius: 2, offset: Offset(-1, -1)),
                        ],
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SizedBox(
                              width: 76,
                              height: 76,
                              child: product.imageUrl == null || product.imageUrl!.isEmpty
                                  ? const ColoredBox(
                                      color: DughryColors.beigeRaised,
                                      child: Icon(Icons.shopping_bag_rounded, color: DughryColors.goldBright, size: 32),
                                    )
                                  : Image.network(
                                      product.imageUrl!,
                                      fit: BoxFit.cover,
                                      // Decode thumbnails near their display size
                                      // instead of retaining full-resolution photos.
                                      cacheWidth: 240,
                                      cacheHeight: 240,
                                      errorBuilder: (_, __, ___) => const ColoredBox(
                                        color: DughryColors.beigeRaised,
                                        child: Icon(Icons.broken_image_outlined, color: DughryColors.goldBright),
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(product.nameAr,
                                    style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
                                if (product.description.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(product.description, maxLines: 2, overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 11)),
                                ],
                                const SizedBox(height: 5),
                                Text('${product.price.toStringAsFixed(2)} ج.م ${product.unitLabel}',
                                    style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w800)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            tooltip: 'أضف للسلة',
                            onPressed: () async {
                              try {
                                await widget.onAddToCart(product);
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('تمت إضافة ${product.nameAr} إلى السلة.')),
                                );
                              } catch (_) {
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('تعذر حفظ المنتج في السلة. تحقق من الاتصال وحاول مرة أخرى.')),
                                );
                              }
                            },
                            icon: const Icon(Icons.add_shopping_cart_rounded),
                          ),
                        ],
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
}

class _CatalogResultsTabView extends StatefulWidget {
  final String categoryId;
  final VoidCallback onClear;
  final Future<void> Function(DughryCatalogProduct) onAddToCart;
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
  String? _center;
  List<ProviderDirectoryRecord> _categoryProviders = [];
  bool _loadingProviders = true;
  String? _providerLoadError;

  // Normalize Arabic location labels before matching server records. This
  // prevents invisible spaces, diacritics, and common Arabic letter variants
  // from hiding an otherwise active provider or catalog item.
  String _normalizeAreaLabel(String value) =>
      DughryLocationStore.normalizeAreaLabel(value);

  @override
  void initState() {
    super.initState();
    _loadPublicProviders();
  }

  Future<void> _loadPublicProviders({String? governorateId}) async {
    final selectedId = governorateId ??
        _governorateId ??
        DughryLocationStore.selectedGovernorateId;
    final gov = DughryLocationStore.governorates.firstWhere(
      (g) => g.id == selectedId,
      orElse: () => DughryLocationStore.currentGovernorate,
    );
    if (mounted) {
      setState(() {
        _loadingProviders = true;
        _providerLoadError = null;
      });
    }
    try {
      final loaded = await DughryPortalStore.loadPublicProvidersForCategory(
        categoryId: widget.categoryId,
        governorateAr: gov.nameAr,
        limit: 100,
      );
      if (!mounted) return;
      setState(() {
        _categoryProviders = loaded;
        _loadingProviders = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _providerLoadError = error.toString();
        _loadingProviders = false;
      });
    }
  }

  Future<void> _openProviderMenu(
    BuildContext context,
    ProviderDirectoryRecord provider,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _ProviderCatalogPage(
          provider: provider,
          categoryId: widget.categoryId,
          onAddToCart: widget.onAddToCart,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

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
    final availableCenters = DughryLocationStore.areasForGovernorate(gov.id);
    final center = _center ??
        (gov.id == DughryLocationStore.selectedGovernorateId
            ? DughryLocationStore.selectedCenter
            : (availableCenters.isNotEmpty ? availableCenters.first : ''));
    final normalizedGovernorate = _normalizeAreaLabel(gov.nameAr);
    final normalizedCenter = _normalizeAreaLabel(center);
    // Product catalogues are loaded only after a customer opens a provider.
    // Keep category discovery limited to the selected category/governorate.
    final products = <DughryCatalogProduct>[];
    final providers = _categoryProviders.where((provider) =>
      _normalizeAreaLabel(provider.governorateAr) == normalizedGovernorate &&
      _normalizeAreaLabel(DughryLocationStore.canonicalServiceCityLabel(provider.addressOrCenter)) == normalizedCenter).toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        IconButton(onPressed: widget.onClear, icon: const Icon(Icons.arrow_forward_rounded, color: DughryColors.goldBright)),
        Expanded(child: Text(category.titleAr, style: const TextStyle(color: DughryColors.goldBright, fontSize: 20, fontWeight: FontWeight.w900))),
      ]),
      DropdownButtonFormField<String>(
        value: _governorateId ?? DughryLocationStore.selectedGovernorateId,
        dropdownColor: DughryColors.beigeSurface,
        decoration: const InputDecoration(labelText: 'المحافظة', border: OutlineInputBorder()),
        items: DughryLocationStore.governorates.map((g) => DropdownMenuItem(value: g.id, child: Text(g.nameAr))).toList(),
        onChanged: (v) {
          setState(() {
            _governorateId = v;
            _center = null;
          });
          if (v != null) _loadPublicProviders(governorateId: v);
        },
      ),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        value: availableCenters.contains(center) ? center : null,
        dropdownColor: DughryColors.beigeSurface,
        decoration: const InputDecoration(labelText: 'المركز / المنطقة', border: OutlineInputBorder()),
        items: availableCenters.map((area) => DropdownMenuItem(value: area, child: Text(area))).toList(),
        onChanged: (v) => setState(() => _center = v),
      ),
      const SizedBox(height: 12),
      Text('النتائج في ${gov.nameAr} — $center', style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
      const SizedBox(height: 12),
      if (!_loadingProviders && providers.isEmpty) Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: DughryColors.beigeSurface, borderRadius: BorderRadius.circular(18), border: Border.all(color: DughryColors.goldMuted)),
        child: const Column(children: [
          Icon(Icons.search_off_rounded, color: DughryColors.goldBright, size: 36),
          SizedBox(height: 10),
          Text('لا توجد نتائج مسجلة في هذه المنطقة حالياً', textAlign: TextAlign.center, style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.bold)),
          SizedBox(height: 5),
          Text('يمكنك تغيير المحافظة أو الرجوع لاختيار قسم آخر.', textAlign: TextAlign.center, style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
        ]),
      ),
      if (_loadingProviders) const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator())),
      if (_providerLoadError != null && !_loadingProviders) Padding(padding: const EdgeInsets.all(16), child: Text('تعذر تحميل مقدمي الخدمة. حاول مرة أخرى.', style: const TextStyle(color: DughryColors.inkText))),
      if (providers.isNotEmpty) ...[
        const Padding(padding: EdgeInsets.only(bottom: 9), child: Text('مقدمو الخدمات المعتمدون', style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 15))),
        GridView.builder(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: providers.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 11, mainAxisSpacing: 12, childAspectRatio: 0.64),
          itemBuilder: (context, index) {
            final provider = providers[index];
            final providerProducts = products.where((product) => product.providerId == provider.id).toList();
            final providerIcon = provider.role == UserRoleType.doctor
                ? Icons.medical_services_rounded
                : provider.role == UserRoleType.technician
                    ? Icons.handyman_rounded
                    : provider.role == UserRoleType.hotelOwner
                        ? Icons.hotel_rounded
                        : provider.role == UserRoleType.restaurantOwner
                            ? Icons.restaurant_rounded
                            : Icons.storefront_rounded;
            return Material(
              color: DughryColors.beigeSurface,
              borderRadius: BorderRadius.circular(19),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () async {
                  if (provider.role.isProvider) {
                    await _openProviderMenu(context, provider);
                    if (mounted) setState(() {});
                  } else {
                    showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
                      backgroundColor: DughryColors.beigeSurface,
                      title: Text(provider.fullName),
                      content: Text('${provider.role.labelAr}\n${provider.primaryDetail}\n${provider.governorateAr} • ${provider.addressOrCenter}'),
                      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق'))],
                    ));
                  }
                },
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(flex: 5, child: Container(
                    margin: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(colors: [Color(0xFF245E50), DughryColors.royalNavySurface]),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: provider.profileImagePath != null && provider.profileImagePath!.trim().isNotEmpty
                        ? Image.network(
                            dughrySupabase.storage.from('provider-profiles').getPublicUrl(provider.profileImagePath!),
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Center(child: Icon(providerIcon, size: 62, color: DughryColors.goldBright)),
                          )
                        : Center(child: Icon(providerIcon, size: 62, color: DughryColors.goldBright)),
                  )),
                  Expanded(flex: 5, child: Padding(padding: const EdgeInsets.fromLTRB(9, 2, 9, 9), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(provider.fullName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900, fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(provider.primaryDetail, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                    const Spacer(),
                    Text('${provider.role.labelAr} • ${provider.governorateAr}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: DughryColors.goldBright, fontSize: 10, fontWeight: FontWeight.bold)),
                    Text(provider.addressOrCenter, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
                    if (provider.role.isProvider) ...[
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 34,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: DughryColors.goldBright,
                            foregroundColor: DughryColors.royalNavyDeep,
                            padding: const EdgeInsets.symmetric(horizontal: 7),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () async {
                            await _openProviderMenu(context, provider);
                            if (mounted) setState(() {});
                          },
                          icon: const Icon(Icons.shopping_cart_checkout_rounded, size: 15),
                          label: Text(
                            widget.categoryId == 'restaurants'
                                ? 'عرض المنيو والشراء'
                                : widget.categoryId == 'hotels'
                                    ? 'عرض الخدمات والحجز'
                                    : widget.categoryId == 'transport'
                                        ? 'اطلب الخدمة'
                                        : (widget.categoryId == 'doctor_booking' || widget.categoryId == 'technicians' || widget.categoryId == 'lawyers')
                                            ? 'عرض الخدمات والأسعار'
                                            : widget.categoryId == 'open_market'
                                            ? 'عرض المنتج'
                                            : 'عرض المنتجات',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ],
                  ]))),
                ]),
              ),
            );
          },
        ),
      ],
      if (false && products.isNotEmpty) GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: products.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 11,
          mainAxisSpacing: 12,
          childAspectRatio: 0.70,
        ),
        itemBuilder: (context, index) {
          final p = products[index];
          return Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF245E50), DughryColors.royalNavyCard, Color(0xFF123B32)],
              ),
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: DughryColors.silverPrimary.withValues(alpha: 0.42)),
              boxShadow: const [
                BoxShadow(color: Color(0x44000000), blurRadius: 11, offset: Offset(0, 5)),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 6,
                  child: Container(
                    margin: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [
                          category.accentColor.withValues(alpha: 0.36),
                          DughryColors.royalNavySurface,
                        ],
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.32),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(p.badge, style: const TextStyle(
                              color: DughryColors.inkText, fontSize: 8, fontWeight: FontWeight.w700)),
                          ),
                        ),
                        Center(
                          child: _DughryFloatingCategoryImage(
                            categoryId: p.categoryId,
                            size: 108,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(9, 2, 9, 9),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          p.nameAr,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: DughryColors.inkText,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${p.categoryTitleAr} • ${p.governorateAr}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: DughryColors.inkText, fontSize: 9),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${p.price.toStringAsFixed(0)} ج.م',
                                maxLines: 1,
                                style: const TextStyle(
                                  color: DughryColors.goldBright,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Material(
                              color: DughryColors.silverPrimary,
                              borderRadius: BorderRadius.circular(11),
                              child: InkWell(
                                onTap: () => widget.onAddToCart(p),
                                borderRadius: BorderRadius.circular(11),
                                child: const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Icon(Icons.add_shopping_cart_rounded,
                                      color: DughryColors.inkText, size: 18),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(p.unitLabel, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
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
    Color(0xFF1B5144),
    Color(0xFF2E6B5A),
    Color(0xFF45675B),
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
        .where((category) => DughryAppStateStore.isCategoryVisible(category.id))
        .toList();
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 22),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 16,
        childAspectRatio: 0.76,
      ),
      itemCount: visibleCategories.length,
      itemBuilder: (_, index) {
        final cat = visibleCategories[index];
        final isSelected = selectedCategoryId == cat.id;
        final glow = cat.accentColor.withValues(alpha: isSelected ? 0.34 : 0.22);
        return InkWell(
          onTap: () => onPickCategory(cat.id),
          borderRadius: BorderRadius.circular(23),
          child: Stack(
            children: [
              Positioned(
                left: 5,
                right: 5,
                top: 9,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: DughryColors.beigeRaised,
                    borderRadius: BorderRadius.circular(23),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.34),
                        blurRadius: 15,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: 8,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white,
                        DughryColors.beigeSurface,
                        DughryColors.beigeRaised,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(23),
                    border: Border.all(
                      color: isSelected
                          ? DughryColors.goldPrimary
                          : DughryColors.goldMuted.withValues(alpha: 0.48),
                      width: isSelected ? 1.8 : 1.1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: glow,
                        blurRadius: isSelected ? 18 : 12,
                        spreadRadius: isSelected ? 1 : 0,
                        offset: const Offset(0, 2),
                      ),
                      const BoxShadow(
                        color: Color(0x55000000),
                        blurRadius: 8,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 102,
                            height: 102,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  cat.accentColor.withValues(alpha: 0.48),
                                  cat.accentColor.withValues(alpha: 0.04),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: cat.accentColor.withValues(alpha: 0.28),
                                  blurRadius: 22,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                          ),
                          _DughryFloatingCategoryImage(
                            categoryId: cat.id,
                            size: 96,
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Text(
                        cat.titleAr,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: DughryColors.inkText,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          shadows: [
                            Shadow(color: Colors.white70, blurRadius: 2, offset: Offset(0, -1)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        cat.groupType,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: DughryColors.royalNavyMid,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (isSelected) ...[
                        const SizedBox(height: 5),
                        const Icon(Icons.check_circle_rounded,
                            color: DughryColors.goldMuted, size: 16),
                      ],
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 9,
                right: 9,
                child: Container(
                  width: 27,
                  height: 27,
                  decoration: BoxDecoration(
                    color: DughryColors.beigeRaised,
                    shape: BoxShape.circle,
                    border: Border.all(color: DughryColors.beigeRaised),
                  ),
                  child: Icon(cat.icon, size: 14, color: DughryColors.royalNavyMid),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _professionalServiceModeLabel(String mode) {
  switch (mode) {
    case 'clinic': return 'في العيادة';
    case 'home_visit': return 'زيارة منزلية';
    case 'online': return 'أونلاين';
    case 'workshop': return 'في مقر الفني';
    case 'office': return 'في مكتب المحامي';
    case 'phone': return 'استشارة هاتفية';
    default: return 'طريقة الخدمة غير محددة';
  }
}

Future<bool> _ensureCustomerReadyForCheckout(BuildContext context) async {
  if (DughryCustomerAuthStore.isSignedIn &&
      DughryCustomerAuthStore.profile != null) {
    return true;
  }
  final name = TextEditingController(
    text: DughryCustomerAuthStore.profile?['full_name'] as String? ?? '',
  );
  final phone = TextEditingController(
    text: DughryCustomerAuthStore.profile?['phone'] as String? ?? '',
  );
  final country = TextEditingController(
    text: DughryCustomerAuthStore.profile?['country_ar'] as String? ?? 'مصر',
  );
  final workplace = TextEditingController(
    text: DughryCustomerAuthStore.profile?['workplace_text'] as String? ?? '',
  );
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: DughryColors.beigeSurface,
      title: const Text('بيانات التوصيل',
          style: TextStyle(color: DughryColors.inkText)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'مرة واحدة فقط: اكتب اسمك ورقم هاتف للتواصل. لا نطلب بريدًا إلكترونيًا أو كلمة مرور.',
            style: TextStyle(color: DughryColors.inkText, fontSize: 12),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: name,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'اسم العميل'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'رقم الهاتف'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: country,
            decoration: const InputDecoration(labelText: 'بلد الإقامة'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: workplace,
            decoration: const InputDecoration(labelText: 'اسم القرية / مكان العمل أو العنوان التفصيلي (اختياري)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('لاحقًا'),
        ),
        FilledButton(
          onPressed: () {
            if (name.text.trim().isEmpty || phone.text.trim().isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('اكتب الاسم ورقم الهاتف لإتمام الطلب.'),
              ));
              return;
            }
            Navigator.pop(dialogContext, true);
          },
          child: const Text('متابعة كضيف'),
        ),
      ],
    ),
  );
  if (confirmed == true) {
    try {
      await DughryCustomerAuthStore.createOrUpdateAccount(
        fullName: name.text,
        phone: phone.text,
        governorate: DughryLocationStore.currentGovernorate.nameAr,
        center: DughryLocationStore.selectedCenter,
        country: country.text,
        workplace: workplace.text,
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('تعذر تجهيز حساب العميل: $error'),
        ));
      }
      name.dispose();
      phone.dispose();
      country.dispose();
      workplace.dispose();
      return false;
    }
  }
  name.dispose();
  phone.dispose();
  country.dispose();
  workplace.dispose();
  return confirmed == true;
}


Future<Map<String, dynamic>?> _collectProfessionalServiceSchedule(
  BuildContext context,
  Set<String> categories,
) async {
  final now = DateTime.now();
  DateTime selectedDate = DateTime(now.year, now.month, now.day + 1);
  TimeOfDay selectedTime = const TimeOfDay(hour: 10, minute: 0);
  final modes = <String, String>{
    for (final category in categories)
      category: category == 'doctor_booking'
          ? 'clinic'
          : category == 'technicians'
              ? 'home_visit'
              : 'office',
  };
  final notes = TextEditingController();
  final result = await showDialog<Map<String, dynamic>>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) {
        String dateLabel(DateTime value) =>
            '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
        String timeLabel(TimeOfDay value) =>
            '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
        List<DropdownMenuItem<String>> choices(String category) {
          final values = category == 'doctor_booking'
              ? const [('clinic','في العيادة'),('home_visit','زيارة منزلية'),('online','استشارة أونلاين')]
              : category == 'technicians'
                  ? const [('home_visit','زيارة منزلية'),('workshop','في مقر الفني')]
                  : const [('office','في مكتب المحامي'),('online','استشارة أونلاين'),('phone','استشارة هاتفية')];
          return values.map((v) => DropdownMenuItem<String>(
            value: v.$1, child: Text(v.$2, style: const TextStyle(color: DughryColors.inkText)),
          )).toList();
        }
        String categoryTitle(String id) {
          final matches = DughryAppStateStore.categories
              .where((item) => item.id == id).toList();
          return matches.isEmpty ? id : matches.first.titleAr;
        }
        return AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: const Text('تحديد موعد الخدمة', style: TextStyle(color: DughryColors.inkText)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('حدد الموعد المطلوب. الموعد يُرسل لمقدم الخدمة لتأكيد التوفر، وليس تأكيدًا فوريًا للحجز.',
                style: TextStyle(color: DughryColors.royalNavyMid, fontSize: 12)),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: dialogContext,
                    initialDate: selectedDate,
                    firstDate: DateTime(now.year, now.month, now.day),
                    lastDate: now.add(const Duration(days: 90)),
                  );
                  if (picked != null) setDialogState(() => selectedDate = picked);
                },
                icon: const Icon(Icons.calendar_month),
                label: Text('التاريخ: ${dateLabel(selectedDate)}'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showTimePicker(context: dialogContext, initialTime: selectedTime);
                  if (picked != null) setDialogState(() => selectedTime = picked);
                },
                icon: const Icon(Icons.access_time),
                label: Text('الساعة: ${timeLabel(selectedTime)}'),
              ),
              const SizedBox(height: 8),
              ...categories.map((category) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DropdownButtonFormField<String>(
                  value: modes[category],
                  decoration: InputDecoration(labelText: 'طريقة الخدمة — ${categoryTitle(category)}'),
                  items: choices(category),
                  onChanged: (value) {
                    if (value != null) setDialogState(() => modes[category] = value);
                  },
                ),
              )),
              TextField(
                controller: notes,
                maxLines: 2,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات لمقدم الخدمة (اختياري)',
                  hintText: 'اكتب تفاصيل تساعد مقدم الخدمة',
                ),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                final scheduled = DateTime(
                  selectedDate.year, selectedDate.month, selectedDate.day,
                  selectedTime.hour, selectedTime.minute,
                );
                if (!scheduled.isAfter(DateTime.now().add(const Duration(minutes: 15))) ||
                    scheduled.isAfter(DateTime.now().add(const Duration(days: 90)))) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('اختر موعدًا بعد 15 دقيقة وخلال 90 يومًا.'),
                  ));
                  return;
                }
                Navigator.pop(dialogContext, {
                  'scheduledAt': scheduled,
                  'modes': Map<String, String>.from(modes),
                  'notes': notes.text.trim(),
                });
              },
              child: const Text('حفظ الموعد والمتابعة'),
            ),
          ],
        );
      },
    ),
  );
  notes.dispose();
  return result;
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
                  color: DughryColors.inkText,
                  size: 45,
                ),
              ),
              const SizedBox(height: 17),
              const Text(
                'سلتك لسه فاضية',
                style: TextStyle(
                  color: DughryColors.inkText,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'اختار المنتجات والخدمات اللي محتاجها من أقسام دوجري، وهتلاقيها هنا.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: DughryColors.inkText,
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
                      Color(0xFF245E50),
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
                        color: DughryColors.inkText,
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
                              color: DughryColors.inkText,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${entry.lineTotal.toStringAsFixed(0)} ج.م',
                            style: const TextStyle(
                              color: DughryColors.inkText,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'الكمية: ${entry.quantity}',
                            style: const TextStyle(
                              color: DughryColors.inkText,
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
                          onPressed: () async {
                            await DughryAppStateStore.addToCart(entry.product);
                            onChanged();
                          },
                        ),
                        const SizedBox(height: 7),
                        _cartQuantityButton(
                          icon: Icons.remove_rounded,
                          color: DughryColors.crimsonRed,
                          onPressed: () async {
                            await DughryAppStateStore.decrementOrRemove(entry.product.id);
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
              colors: [Color(0xFF245E50), DughryColors.royalNavyDeep],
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
                      color: DughryColors.inkText,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${DughryAppStateStore.cartSubtotal.toStringAsFixed(0)} ج.م',
                    style: const TextStyle(
                      color: DughryColors.inkText,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () async {
                  final ready = await _ensureCustomerReadyForCheckout(context);
                  if (!ready) return;
                  final professionalEntries = items.where((entry) =>
                      DughryProfessionalServiceFlow.isProfessionalCategory(entry.product.categoryId)).toList();
                  final serviceCategories = professionalEntries
                      .map((entry) => entry.product.categoryId).toSet();
                  final professionalProviders = professionalEntries
                      .map((entry) => entry.product.providerId).whereType<String>().toSet();
                  if (serviceCategories.length > 1 || professionalProviders.length > 1) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('كل حجز مهني يتم منفصلًا: اختر طبيبًا واحدًا أو فنيًا واحدًا أو محاميًا واحدًا في كل عملية.'),
                    ));
                    return;
                  }
                  Map<String, dynamic>? serviceSchedule;
                  if (serviceCategories.isNotEmpty) {
                    serviceSchedule = await _collectProfessionalServiceSchedule(context, serviceCategories);
                    if (serviceSchedule == null) return;
                  }
                  try {
                    final created = await DughryAppStateStore.checkoutCart(
                      locationLabel, serviceSchedule: serviceSchedule);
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
                        backgroundColor: DughryColors.royalNavyMid,
                        content: Text('تم إرسال ${created.length} طلب/طلبات إلى التجار المعنيين بنجاح.'),
                      ),
                    );
                  } catch (error) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تعذر إرسال الطلب إلى الخادم؛ السلة محفوظة ويمكنك المحاولة مرة أخرى. $error'),
                      ),
                    );
                  }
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

class _OrdersTabView extends StatefulWidget {
  const _OrdersTabView();

  @override
  State<_OrdersTabView> createState() => _OrdersTabViewState();
}

class _OrdersTabViewState extends State<_OrdersTabView> {
  bool _loading = false;
  String? _error;
  Set<String> _reviewedOrderIds = {};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (!DughryCustomerAuthStore.isSignedIn) return;
    setState(() { _loading = true; _error = null; });
    try {
      await DughryAppStateStore.refreshCustomerOrders();
      final userId = DughryCustomerAuthStore.userId;
      if (userId != null) {
        final reviews = await dughrySupabase
            .from('customer_order_reviews')
            .select('order_id')
            .eq('customer_user_id', userId);
        _reviewedOrderIds = (reviews as List)
            .map((row) => (row as Map)['order_id'] as String)
            .toSet();
      }
    } catch (error) {
      _error = 'تعذر تحميل طلباتك من الخادم: $error';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmReceived(DughryOrderRecord order) async {
    try {
      await dughrySupabase.rpc(
        order.isProfessionalService
            ? 'confirm_professional_service_completion'
            : 'confirm_customer_order_received',
        params: {'p_order_id': order.orderId},
      );
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(order.isProfessionalService
              ? 'تم تأكيد إتمام الخدمة وإبلاغ مقدم الخدمة.'
              : 'تم تأكيد استلام الطلب وإبلاغ الإدارة.'),
        ));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تأكيد الإتمام: $error')),
        );
      }
    }
  }

  Future<void> _confirmPayment(DughryOrderRecord order) async {
    try {
      await dughrySupabase.rpc(
        order.isProfessionalService
            ? 'confirm_professional_service_customer_payment'
            : 'confirm_customer_order_payment',
        params: {'p_order_id': order.orderId},
      );
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(order.isProfessionalService
              ? 'تم تسجيل تأكيد دفع قيمة الخدمة. بانتظار تأكيد مقدم الخدمة.'
              : 'تم تسجيل تأكيدك للدفع. بانتظار تأكيد التاجر.'),
        ));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تأكيد الدفع: $error')),
        );
      }
    }
  }

  Future<void> _cancelProfessionalBooking(DughryOrderRecord order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إلغاء الحجز'),
        content: const Text('هل تريد إلغاء هذا الحجز؟ يمكن الإلغاء قبل بدء الخدمة فقط.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('تأكيد الإلغاء')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await dughrySupabase.rpc('cancel_professional_service_booking', params: {
        'p_order_id': order.orderId,
      });
      await _refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إلغاء الحجز وإبلاغ مقدم الخدمة.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر إلغاء الحجز: $error')),
      );
    }
  }

  Future<void> _submitReview(DughryOrderRecord order) async {
    var rating = 5;
    final comment = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: const Text('قيّم تجربتك مع التاجر', style: TextStyle(color: DughryColors.goldBright)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<int>(
              initialValue: rating,
              decoration: const InputDecoration(labelText: 'التقييم'),
              items: List.generate(5, (index) => DropdownMenuItem(value: index + 1, child: Text('${index + 1} نجوم'))),
              onChanged: (value) { if (value != null) setDialogState(() => rating = value); },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: comment,
              maxLines: 3,
              maxLength: 1000,
              decoration: const InputDecoration(labelText: 'اكتب رأيك (اختياري)', border: OutlineInputBorder()),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('إرسال التقييم')),
          ],
        ),
      ),
    );
    if (confirmed != true) { comment.dispose(); return; }
    try {
      await dughrySupabase.rpc('submit_customer_order_review', params: {
        'p_order_id': order.orderId,
        'p_rating': rating,
        'p_review_text': comment.text.trim(),
      });
      if (mounted) {
        setState(() => _reviewedOrderIds.add(order.orderId));
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('شكرًا لك، تم حفظ تقييمك.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ التقييم: $error')));
    } finally {
      comment.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = DughryAppStateStore.orders;
    if (_loading && orders.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && orders.isEmpty) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, textAlign: TextAlign.center,
            style: const TextStyle(color: DughryColors.inkText)),
          TextButton.icon(onPressed: _refresh,
            icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
        ]),
      ));
    }
    if (!DughryCustomerAuthStore.isSignedIn && orders.isEmpty) {
      return const Center(child: Padding(
        padding: EdgeInsets.all(24),
        child: Text('استخدم دوجري كضيف من حسابي أو أكمل اسمك ورقم هاتفك عند أول طلب علشان تحفظ طلباتك على جهازك.',
          textAlign: TextAlign.center,
          style: TextStyle(color: DughryColors.inkText)),
      ));
    }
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
                  color: DughryColors.inkText,
                  size: 43,
                ),
              ),
              const SizedBox(height: 17),
              const Text(
                'لسه مفيش طلبات',
                style: TextStyle(
                  color: DughryColors.inkText,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'لما تعمل أول طلب من دوجري، هتقدر تتابع تفاصيله وحالته من هنا.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: DughryColors.inkText,
                  fontSize: 12,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.builder(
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
                Color(0xFF245E50),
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
                    color: DughryColors.inkText,
                    size: 21,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'طلب #${o.orderId}',
                      style: const TextStyle(
                        color: DughryColors.inkText,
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
                        color: DughryColors.inkText,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                o.itemsSummary.isEmpty ? o.summaryText : o.itemsSummary,
                style: const TextStyle(
                  color: DughryColors.inkText,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              if (o.serviceScheduledAt != null) ...[
                const SizedBox(height: 8),
                Row(children: [
                  const Icon(Icons.event_available, color: DughryColors.goldBright, size: 17),
                  const SizedBox(width: 6),
                  Expanded(child: Text(
                    'الموعد المطلوب: ${o.serviceScheduledAt!.toLocal().toString().substring(0, 16)} • ${_professionalServiceModeLabel(o.serviceMode)}',
                    style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800),
                  )),
                ]),
                Text('حالة الحجز: ${DughryProfessionalServiceFlow.bookingStatusLabel(o.serviceBookingStatus)}',
                  style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800)),
                if (o.serviceNotes.isNotEmpty)
                  Text('ملاحظاتك: ${o.serviceNotes}', style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              ],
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
                        color: DughryColors.inkText,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  Text(
                    '${o.totalAmount.toStringAsFixed(0)} ج.م',
                    style: const TextStyle(
                      color: DughryColors.inkText,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              if (o.isProfessionalService &&
                  o.serviceBookingStatus == 'awaiting_customer_confirmation') ...[
                const SizedBox(height: 12),
                SizedBox(width: double.infinity, child: FilledButton.icon(
                  onPressed: () => _confirmReceived(o),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('تأكيد إتمام الخدمة'),
                )),
              ] else if (!o.isProfessionalService &&
                  o.deliveryStatus == 'delivered' && o.customerReceivedAt == null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _confirmReceived(o),
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: const Text('تأكيد استلام الطلب'),
                  ),
                ),
              ],
              if (o.isProfessionalService &&
                  {'pending_provider','confirmed'}.contains(o.serviceBookingStatus)) ...[
                const SizedBox(height: 6),
                SizedBox(width: double.infinity, child: TextButton.icon(
                  onPressed: () => _cancelProfessionalBooking(o),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('إلغاء الحجز'),
                )),
              ],
              if (o.customerReceivedAt != null) ...[
                const SizedBox(height: 10),
                const Row(
                  children: [
                    Icon(Icons.verified_rounded, color: Colors.greenAccent, size: 18),
                    SizedBox(width: 6),
                    Text('تم تأكيد استلامك للطلب', style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  o.paymentStatus == 'confirmed'
                      ? 'الدفع: تم التأكيد من العميل والتاجر'
                      : o.customerPaidAt != null && o.merchantPaidAt == null
                          ? 'الدفع: أكدت الدفع — بانتظار تأكيد التاجر'
                          : o.merchantPaidAt != null && o.customerPaidAt == null
                              ? 'الدفع: التاجر أكد التحصيل — بانتظار تأكيدك'
                              : 'الدفع: لم يتم تأكيده من الطرفين بعد',
                  style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                if (o.paymentMethod == 'cash_on_delivery' &&
                    o.paymentStatus != 'confirmed' &&
                    o.customerPaidAt == null) ...[
                  const SizedBox(height: 8),
                  SizedBox(width: double.infinity, child: OutlinedButton.icon(
                    onPressed: () => _confirmPayment(o),
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('تأكيد أنني دفعت المبلغ'),
                  )),
                ],
                if (!_reviewedOrderIds.contains(o.orderId)) ...[
                  const SizedBox(height: 8),
                  SizedBox(width: double.infinity, child: OutlinedButton.icon(
                    onPressed: () => _submitReview(o),
                    icon: const Icon(Icons.star_rate_rounded),
                    label: Text(o.isProfessionalService ? 'قيّم مقدم الخدمة' : 'قيّم التاجر والطلب'),
                  )),
                ] else
                  const Padding(padding: EdgeInsets.only(top: 7), child: Text('شكرًا لك، تم تسجيل تقييمك.', style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w700))),
              ],
            ],
          ),
        );
      },
    ));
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
  UserRoleType? _approvedProviderRole;
  bool _roleWasManuallySelected = false;
  bool _showProfileEditor = false;
  bool _showActivityManager = false;
  StreamSubscription<AuthState>? _providerAuthSubscription;

  @override
  void initState() {
    super.initState();
    _formRole = UserRoleType.registrationOptions.contains(widget.activeRole)
        ? widget.activeRole
        : UserRoleType.customer;
    _restoreRegisteredProviderRole();
    _providerAuthSubscription =
        dughrySupabase.auth.onAuthStateChange.listen((_) {
      _roleWasManuallySelected = false;
      _restoreRegisteredProviderRole();
    });
  }

  @override
  void dispose() {
    _providerAuthSubscription?.cancel();
    super.dispose();
  }

  Future<void> _restoreRegisteredProviderRole() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null || DughryPortalStore.isAdminAuthenticated) {
      if (mounted) setState(() => _approvedProviderRole = null);
      return;
    }
    if (mounted) setState(() => _approvedProviderRole = null);
    try {
      final rows = await dughrySupabase
          .from('registration_requests')
          .select('id,role,provider_type,status')
          .eq('user_id', user.id)
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .limit(20);
      UserRoleType? resolvedRole;
      for (final raw in rows as List) {
        final row = Map<String, dynamic>.from(raw as Map);
        final storedRole = row['role'] as String?;
        final providerType = row['provider_type'] as String?;
        String? categoryKey;
        if (providerType == 'merchant' || storedRole == 'merchant') {
          final providerId = row['id'] as String?;
          if (providerId != null) {
            final directory = await dughrySupabase
                .from('provider_directory')
                .select('category_key')
                .eq('provider_id', providerId)
                .maybeSingle();
            categoryKey = directory?['category_key'] as String?;
          }
        }
        resolvedRole = UserRoleType.fromProviderRecord(
          providerType: providerType,
          storedRole: storedRole,
          categoryKey: categoryKey,
        );
        if (resolvedRole != null && resolvedRole != UserRoleType.merchant) {
          if (!_roleWasManuallySelected || resolvedRole == _formRole) break;
          resolvedRole = null;
        }
      }
      if (!mounted) return;
      // Always retain the approved provider role, even when the user manually
      // selects a role tab. Otherwise the provider action buttons disappear.
      final approvedForSelection = _roleWasManuallySelected
          ? (resolvedRole == _formRole ? resolvedRole : null)
          : resolvedRole;
      if (approvedForSelection == null) {
        setState(() => _approvedProviderRole = null);
        return;
      }
      setState(() {
        _approvedProviderRole = approvedForSelection;
        if (!_roleWasManuallySelected) _formRole = approvedForSelection;
      });
      if (!_roleWasManuallySelected) widget.onRoleChanged(approvedForSelection);
    } catch (error) {
      debugPrint('DUGHRY provider role restore skipped: $error');
    }
  }

  @override
  void didUpdateWidget(covariant _AccountAndAdminTabView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeRole != widget.activeRole) {
      _formRole = UserRoleType.registrationOptions.contains(widget.activeRole)
          ? widget.activeRole
          : UserRoleType.customer;
    }
  }

  Future<void> _signOutProvider() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('تسجيل الخروج', style: TextStyle(color: DughryColors.inkText)),
        content: const Text('هل تريد تسجيل الخروج من حساب مؤدي الخدمة؟',
            style: TextStyle(color: DughryColors.inkText)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await DughryPortalStore.signOutProvider();
      if (!mounted) return;
      _roleWasManuallySelected = false;
      setState(() {
        _approvedProviderRole = null;
        _formRole = UserRoleType.customer;
        _showProfileEditor = false;
        _showActivityManager = false;
      });
      widget.onRoleChanged(UserRoleType.customer);
      widget.onRefresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تسجيل الخروج: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdminMode = widget.activeRole == UserRoleType.admin;
    if (isAdminMode) {
      return _AdminPreviewPanel(
        onLogout: () async {
          await DughryPortalStore.signOutAdmin();
          if (mounted) {
            widget.onRoleChanged(UserRoleType.customer);
            setState(() => _formRole = UserRoleType.customer);
          }
        },
      );
    }

    // An admin identity must never be treated as a customer/provider identity.
    // Offer an explicit, safe switch instead of showing a misleading signup
    // form that fails later with an admin-code message.
    final adminSession = DughryPortalStore.isAdminAuthenticated;
    if (adminSession) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: DughryColors.beigeSurface,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.admin_panel_settings_rounded,
                      color: DughryColors.goldBright, size: 42),
                  const SizedBox(height: 10),
                  const Text(
                    'جلسة الإدارة مفتوحة حاليًا',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: DughryColors.inkText,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'لا يمكن استخدام حساب الإدارة كحساب عميل أو مقدم خدمة. '
                    'للانتقال إلى حسابك الشخصي، اضغط تبديل الحساب ثم أنشئ حسابك أو سجّل الدخول.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: DughryColors.inkText, height: 1.5),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'تبديل الحساب لا يحذف السلة المحلية أو الطلبات المحفوظة على الجهاز.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: DughryColors.inkText, fontSize: 11),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () async {
                      try {
                        await DughryPortalStore.signOutAdmin();
                        if (!mounted) return;
                        widget.onRoleChanged(UserRoleType.customer);
                        setState(() => _formRole = UserRoleType.customer);
                        widget.onRefresh();
                      } catch (error) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('تعذر تبديل الحساب: $error')),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.switch_account_rounded),
                    label: const Text('تبديل إلى حساب المستخدم'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                Color(0xFF245E50),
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
                      color: DughryColors.inkText,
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
                            color: DughryColors.inkText,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'اختار نوع الحساب المناسب ليك',
                          style: TextStyle(
                            color: DughryColors.inkText,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      avatar: const Icon(Icons.person_rounded, size: 18),
                      label: const Text('حساب عميل'),
                      selected: _formRole == UserRoleType.customer,
                      onSelected: (_) {
                        _roleWasManuallySelected = true;
                        widget.onRoleChanged(UserRoleType.customer);
                        setState(() => _formRole = UserRoleType.customer);
                        unawaited(_restoreRegisteredProviderRole());
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      avatar: const Icon(Icons.storefront_rounded, size: 18),
                      label: const Text('حساب مؤدي خدمة'),
                      selected: _formRole.isProvider,
                      onSelected: (_) {
                        final providers = UserRoleType.registrationOptions
                            .where((role) => role.isProvider)
                            .toList();
                        final nextRole = _formRole.isProvider
                            ? _formRole
                            : providers.first;
                        _roleWasManuallySelected = true;
                        widget.onRoleChanged(nextRole);
                        setState(() => _formRole = nextRole);
                        unawaited(_restoreRegisteredProviderRole());
                      },
                    ),
                  ),
                ],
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
              color: DughryColors.beigeSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: DughryColors.borderSubtle),
            ),
            child: const Text(
              'لوحة الإدارة محجوبة في هذه النسخة التجريبية. سيتم تفعيلها بعد ربط تسجيل دخول آمن وخادم لحفظ طلبات التجار والفنيين والأطباء.',
              style: TextStyle(color: DughryColors.inkText),
            ),
          ),
        ] else ...[
          if (_formRole.isProvider) ...[
            DropdownButtonFormField<UserRoleType>(
              initialValue: _formRole,
              dropdownColor: DughryColors.beigeSurface,
              decoration: const InputDecoration(
                labelText: 'اختار نوع الخدمة',
                filled: true,
                fillColor: DughryColors.beigeSurface,
              ),
              items: UserRoleType.registrationOptions
                  .where((role) => role.isProvider)
                  .map((role) => DropdownMenuItem(value: role, child: Text(role.labelAr)))
                  .toList(),
              onChanged: (val) {
                if (val != null) {
                  _roleWasManuallySelected = true;
                  widget.onRoleChanged(val);
                  setState(() => _formRole = val);
                  unawaited(_restoreRegisteredProviderRole());
                }
              },
            ),
            const SizedBox(height: 12),
          ],
          if (_formRole.isProvider &&
              dughrySupabase.auth.currentUser != null &&
              _approvedProviderRole == _formRole) ...[
            _MerchantOrdersPanel(role: _formRole),
            Card(
              color: _formRole == UserRoleType.transportProvider
                  ? const Color(0xFFFFFDF7)
                  : DughryColors.royalNavyCard,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'إدارة نشاطك في دوجري',
                      style: TextStyle(
                        color: _formRole == UserRoleType.transportProvider
                            ? const Color(0xFF123B32)
                            : DughryColors.goldBright,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => setState(() {
                              _showProfileEditor = !_showProfileEditor;
                              _showActivityManager = false;
                            }),
                            icon: const Icon(Icons.edit_rounded),
                            label: const Text('تعديل بياناتي'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => setState(() {
                              _showActivityManager = !_showActivityManager;
                              _showProfileEditor = false;
                            }),
                            icon: const Icon(Icons.storefront_rounded),
                            label: const Text('إدارة نشاطي'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _signOutProvider,
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('تسجيل الخروج'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _formRole == UserRoleType.transportProvider
                            ? const Color(0xFF123B32)
                            : DughryColors.goldBright,
                        side: BorderSide(
                          color: _formRole == UserRoleType.transportProvider
                              ? const Color(0xFF123B32)
                              : DughryColors.goldBright,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_showProfileEditor)
              ProviderProfileManagementPanel(
                role: _formRole,
                onChanged: () {
                  widget.onRefresh();
                  setState(() {});
                },
              ),
            if (_showActivityManager)
              _ProviderCatalogPanel(role: _formRole),
          ]
          else if (_formRole == UserRoleType.customer)
            CustomerAccountPanel(onChanged: widget.onRefresh)
          else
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

class _MerchantOrdersPanel extends StatefulWidget {
  final UserRoleType role;

  const _MerchantOrdersPanel({required this.role});

  @override
  State<_MerchantOrdersPanel> createState() => _MerchantOrdersPanelState();
}

class _MerchantOrdersPanelState extends State<_MerchantOrdersPanel> {
  String? _providerId;
  bool _loading = true;
  String? _error;
  List<DughryOrderRecord> _orders = [];
  List<Map<String, dynamic>> _financialLedger = [];
  String? _financialLedgerError;
  String _statementPeriod = 'weekly';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() { _loading = false; _providerId = null; _orders = []; });
      return;
    }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      String? providerId;
      final departmentCategory = switch (widget.role) {
        UserRoleType.restaurantOwner => 'restaurants',
        UserRoleType.supermarketOwner => 'supermarkets',
        UserRoleType.clothingShopOwner => 'clothing',
        UserRoleType.electricalApplianceShopOwner => 'electrical_appliances',
        UserRoleType.sparePartsShopOwner => 'spare_parts',
        UserRoleType.homeToolsShopOwner => 'home_tools',
        UserRoleType.doctor => 'doctor_booking',
        UserRoleType.technician => 'technicians',
        UserRoleType.lawyer => 'lawyers',
        _ => null,
      };
      if (departmentCategory != null) {
        final requests = await dughrySupabase
            .from('registration_requests')
            .select('id')
            .eq('user_id', user.id)
            .inFilter('role', ['merchant', 'doctor', 'technician'])
            .eq('status', 'active')
            .order('created_at', ascending: false)
            .limit(30);
        for (final raw in requests as List) {
          final candidateId = (raw as Map)['id'] as String;
          final directory = await dughrySupabase
              .from('provider_directory')
              .select('category_key')
              .eq('provider_id', candidateId)
              .maybeSingle();
          if (directory?['category_key'] == departmentCategory) {
            providerId = candidateId;
            break;
          }
        }
      } else {
        final request = await dughrySupabase
            .from('registration_requests')
            .select('id')
            .eq('user_id', user.id)
            .eq('role', 'merchant')
            .eq('status', 'active')
            .order('created_at', ascending: false)
            .limit(1)
            .maybeSingle();
        providerId = request?['id'] as String?;
      }
      if (providerId == null) {
        if (mounted) setState(() { _providerId = null; _orders = []; _loading = false; });
        return;
      }
      final rows = await dughrySupabase
          .from('customer_orders')
          .select('order_id,created_at,governorate_ar,summary_text,total_amount,status_text,latitude,longitude,customer_full_name,customer_phone,address_text,admin_approval_status,preparation_status,delivery_status,payment_status,payment_method,customer_paid_at,merchant_paid_at,customer_received_at,commission_rate,commission_amount,provider_confirmation_status,service_scheduled_at,service_mode,service_notes,service_booking_status,service_provider_confirmed_at,service_started_at,service_completed_at,customer_service_confirmed_at,service_cancellation_reason,customer_order_items(product_name,quantity,unit_price,category_id)')
          .eq('assigned_provider_id', providerId)
          .order('created_at', ascending: false)
          .limit(100);
      final orders = (rows as List)
          .map((raw) => DughryAppStateStore._orderFromRemote(
                Map<String, dynamic>.from(raw as Map),
              ))
          .toList();
      var financialLedger = <Map<String, dynamic>>[];
      String? financialLedgerError;
      if (departmentCategory != null) {
        try {
          // Load all ledger entries in pages for the all-time statement.
          const pageSize = 500;
          var offset = 0;
          while (true) {
            final ledgerRows = await dughrySupabase
                .from('provider_financial_ledger')
                .select('order_id,provider_name,service_summary,service_value,dughry_rate,dughry_amount,completed_at,customer_full_name')
                .eq('provider_id', providerId)
                .order('completed_at', ascending: false)
                .range(offset, offset + pageSize - 1);
            final page = (ledgerRows as List)
                .map((row) => Map<String, dynamic>.from(row as Map)).toList();
            financialLedger.addAll(page);
            if (page.length < pageSize) break;
            offset += pageSize;
          }
        } catch (error) {
          financialLedgerError = 'تعذر تحميل إجمالي عمولة دوجري: $error';
        }
      }
      if (mounted) setState(() {
        _providerId = providerId;
        _orders = orders;
        _financialLedger = financialLedger;
        _financialLedgerError = financialLedgerError;
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'تعذر تحميل طلبات النشاط: $error';
      });
    }
  }

  Future<void> _professionalAct(DughryOrderRecord order, String action) async {
    try {
      await dughrySupabase.rpc('update_professional_service_booking', params: {
        'p_order_id': order.orderId,
        'p_action': action,
      });
      await _refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تحديث حالة الحجز وإبلاغ العميل.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحديث الحجز: $error')),
      );
    }
  }

  Future<void> _act(DughryOrderRecord order, String action) async {
    try {
      await dughrySupabase.rpc('update_merchant_order_status', params: {
        'p_order_id': order.orderId,
        'p_action': action,
      });
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث حالة الطلب وإبلاغ العميل.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تحديث الطلب: $error')),
        );
      }
    }
  }

  List<Widget> _actions(DughryOrderRecord order) {
    if ({UserRoleType.doctor, UserRoleType.technician, UserRoleType.lawyer}.contains(widget.role)) {
      if (order.serviceScheduledAt == null || order.paymentStatus == 'confirmed') return [];
      final status = order.serviceBookingStatus.isEmpty ? 'pending_provider' : order.serviceBookingStatus;
      final serviceName = switch (widget.role) {
        UserRoleType.doctor => 'الكشف',
        UserRoleType.technician => 'الزيارة والخدمة',
        _ => 'الاستشارة',
      };
      if (status == 'pending_provider') {
        return [
          FilledButton(onPressed: () => _professionalAct(order, 'confirm_booking'),
            child: const Text('تأكيد الموعد')),
          OutlinedButton(onPressed: () => _professionalAct(order, 'decline_booking'),
            child: const Text('اعتذار عن الحجز')),
        ];
      }
      if (status == 'confirmed') {
        return [FilledButton(onPressed: () => _professionalAct(order, 'start_service'),
          child: Text('بدء $serviceName'))];
      }
      if (status == 'in_progress') {
        return [FilledButton(onPressed: () => _professionalAct(order, 'complete_service'),
          child: Text('تأكيد إتمام $serviceName'))];
      }
      if (status == 'customer_confirmed' &&
          order.paymentMethod == 'cash_on_delivery' &&
          order.merchantPaidAt == null) {
        return [FilledButton.icon(
          onPressed: () async {
            try {
              await dughrySupabase.rpc('confirm_professional_service_provider_payment',
                params: {'p_order_id': order.orderId});
              await _refresh();
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم تسجيل استلام المبلغ وتحديث كشف الحساب.')),
              );
            } catch (error) {
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('تعذر تأكيد استلام المبلغ: $error')),
              );
            }
          },
          icon: const Icon(Icons.payments_rounded),
          label: const Text('تأكيد استلام المبلغ'),
        )];
      }
      return [];
    }
    if (order.statusText == 'ملغي') return [];
    // Restaurant owners control acceptance/rejection; no admin approval is required.
    final canRespondToNewOrder = widget.role == UserRoleType.restaurantOwner ||
        order.adminApprovalStatus != 'approved';
    if (canRespondToNewOrder &&
        order.statusText == 'بانتظار الاستلام') {
      return [
        OutlinedButton(
          onPressed: () => _act(order, 'accept'),
          child: const Text('قبول الطلب'),
        ),
        TextButton(
          onPressed: () => _act(order, 'reject'),
          child: const Text('اعتذار عن الطلب'),
        ),
      ];
    }
    if (order.preparationStatus == 'not_started' &&
        order.statusText == 'تم الاستلام') {
      return [FilledButton(
        onPressed: () => _act(order, 'preparing'),
        child: const Text('بدء التجهيز'),
      )];
    }
    if (order.preparationStatus == 'preparing') {
      return [FilledButton(
        onPressed: () => _act(order, 'ready'),
        child: const Text('الطلب جاهز'),
      )];
    }
    if (order.preparationStatus == 'ready' &&
        order.deliveryStatus == 'not_started') {
      return [FilledButton(
        onPressed: () => _act(order, 'out_for_delivery'),
        child: const Text('خرج للتوصيل'),
      )];
    }
    if (order.deliveryStatus == 'delivered' &&
        order.customerReceivedAt != null &&
        order.paymentMethod == 'cash_on_delivery' &&
        order.merchantPaidAt == null) {
      return [FilledButton.icon(
        onPressed: () => _act(order, 'confirm_payment'),
        icon: const Icon(Icons.payments_rounded),
        label: const Text('تأكيد استلام المبلغ'),
      )];
    }
    if (order.deliveryStatus == 'out_for_delivery') {
      return [FilledButton(
        onPressed: () => _act(order, 'delivered'),
        child: const Text('تأكيد التسليم'),
      )];
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(18),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (_error != null) {
      return Card(
        child: ListTile(
          title: const Text('طلبات نشاطك'),
          subtitle: Text(_error!),
          trailing: IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ),
      );
    }
    if (_providerId == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Text(
            'طلبات نشاطك ستظهر هنا بعد اعتماد حساب مقدم الخدمة من الإدارة.',
            style: TextStyle(color: DughryColors.inkText),
          ),
        ),
      );
    }
    final isFinancialStatementProvider = {
      UserRoleType.clothingShopOwner,
      UserRoleType.restaurantOwner,
      UserRoleType.supermarketOwner,
      UserRoleType.electricalApplianceShopOwner,
      UserRoleType.sparePartsShopOwner,
      UserRoleType.homeToolsShopOwner,
      UserRoleType.doctor,
      UserRoleType.technician,
      UserRoleType.lawyer,
    }.contains(widget.role);
    final providerDepartmentLabel = switch (widget.role) {
      UserRoleType.clothingShopOwner => 'الملابس',
      UserRoleType.restaurantOwner => 'المطاعم',
      UserRoleType.supermarketOwner => 'السوبر ماركت',
      UserRoleType.electricalApplianceShopOwner => 'الأجهزة الكهربائية',
      UserRoleType.sparePartsShopOwner => 'قطع الغيار',
      UserRoleType.homeToolsShopOwner => 'الأدوات والمستلزمات المنزلية',
      UserRoleType.doctor => 'حجز الأطباء',
      UserRoleType.technician => 'خدمات الفنيين والعمال',
      UserRoleType.lawyer => 'المحاماة والاستشارات القانونية',
      _ => 'النشاط',
    };
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayRows = _financialLedger.where((row) {
      final completedAt = DateTime.tryParse(row['completed_at']?.toString() ?? '')?.toLocal();
      return completedAt != null && completedAt.year == today.year &&
          completedAt.month == today.month && completedAt.day == today.day;
    }).toList();
    final todayCommission = todayRows.fold<double>(0, (sum, row) =>
        sum + ((row['dughry_amount'] as num?)?.toDouble() ?? 0));
    final totalRecordedCommission = _financialLedger.fold<double>(0, (sum, row) =>
        sum + ((row['dughry_amount'] as num?)?.toDouble() ?? 0));
    final statementRows = _financialLedger.where((row) {
      final completedAt = DateTime.tryParse(row['completed_at']?.toString() ?? '')?.toLocal();
      if (completedAt == null) return false;
      if (_statementPeriod == 'daily') {
        return completedAt.year == today.year && completedAt.month == today.month && completedAt.day == today.day;
      }
      if (_statementPeriod == 'monthly') {
        return completedAt.year == today.year && completedAt.month == today.month;
      }
      final weekStart = today.subtract(Duration(days: today.weekday - 1));
      return !completedAt.isBefore(weekStart) && completedAt.isBefore(weekStart.add(const Duration(days: 7)));
    }).toList();
    final statementCommission = statementRows.fold<double>(0, (sum, row) =>
        sum + ((row['dughry_amount'] as num?)?.toDouble() ?? 0));
    final statementServiceValue = statementRows.fold<double>(0, (sum, row) =>
        sum + ((row['service_value'] as num?)?.toDouble() ?? 0));
    final providerNetAmount = statementServiceValue - statementCommission;
    return Card(
      color: DughryColors.beigeSurface,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('طلبات نشاطك',
                    style: TextStyle(color: DughryColors.inkText,
                      fontWeight: FontWeight.w900, fontSize: 16)),
                ),
                IconButton(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: 'تحديث الطلبات',
                ),
              ],
            ),
            if (isFinancialStatementProvider) ...[
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: DughryColors.royalNavyDeep,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: DughryColors.borderSubtle),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('عمولة دوجري اليوم على الطلبات المكتملة: ${todayCommission.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 3),
                  Text('إجمالي عمولة دوجري المسجلة: ${totalRecordedCommission.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
                  if (_financialLedgerError != null)
                    Text(_financialLedgerError!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 10)),
                  const Text('يُحتسب مبلغ اليوم بعد اكتمال الطلب وتأكيد الدفع والاستلام.',
                    style: TextStyle(color: DughryColors.textLight, fontSize: 10)),
                ]),
              ),
              const SizedBox(height: 10),
              Text('كشف الحساب المالي — $providerDepartmentLabel',
                style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                ChoiceChip(label: const Text('يومي'), selected: _statementPeriod == 'daily',
                  onSelected: (_) => setState(() => _statementPeriod = 'daily')),
                ChoiceChip(label: const Text('أسبوعي'), selected: _statementPeriod == 'weekly',
                  onSelected: (_) => setState(() => _statementPeriod = 'weekly')),
                ChoiceChip(label: const Text('شهري'), selected: _statementPeriod == 'monthly',
                  onSelected: (_) => setState(() => _statementPeriod = 'monthly')),
              ]),
              Container(
                margin: const EdgeInsets.only(top: 8, bottom: 4),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: DughryColors.beigeRaised,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('عدد الحركات: ${statementRows.length}',
                    style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('إجمالي قيمة الطلبات: ${statementServiceValue.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w700)),
                  Text('مستحق دوجري: ${statementCommission.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
                  Text('صافي مستحق مؤدي الخدمة: ${providerNetAmount.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w700)),
                ]),
              ),
              if (statementRows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('لا توجد حركات مالية في الفترة المحددة.',
                    style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
                )
              else
                ...statementRows.map((entry) {
                  final completed = DateTime.tryParse(entry['completed_at']?.toString() ?? '')?.toLocal();
                  final dateTime = completed == null ? '—' :
                    '${completed.day.toString().padLeft(2, '0')}/${completed.month.toString().padLeft(2, '0')}/${completed.year} • ${completed.hour.toString().padLeft(2, '0')}:${completed.minute.toString().padLeft(2, '0')}';
                  final serviceValue = (entry['service_value'] as num?)?.toDouble() ?? 0;
                  final rate = (entry['dughry_rate'] as num?)?.toDouble() ?? 0;
                  final commissionValue = (entry['dughry_amount'] as num?)?.toDouble() ?? 0;
                  return Card(
                    color: DughryColors.beigeRaised,
                    margin: const EdgeInsets.only(top: 6),
                    child: ListTile(
                      dense: true,
                      title: Text('طلب ${entry['order_id'] ?? '—'} • عمولة ${commissionValue.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800, fontSize: 11)),
                      subtitle: Text('التاريخ والساعة: $dateTime\n'
                        'العميل: ${entry['customer_full_name'] ?? '—'} • ${entry['service_summary'] ?? providerDepartmentLabel}\n'
                        'قيمة الطلب: ${serviceValue.toStringAsFixed(2)} ج.م • نسبة دوجري: ${rate.toStringAsFixed(2)}%',
                        style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                    ),
                  );
                }),
            ],
            if (_orders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('لا توجد طلبات جديدة حتى الآن.',
                  style: TextStyle(color: DughryColors.inkText)),
              )
            else
              ..._orders.map((order) => Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: DughryColors.royalNavyDeep,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: DughryColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('طلب ${order.orderId}',
                      style: const TextStyle(color: DughryColors.textLight,
                        fontWeight: FontWeight.w900)),
                    const SizedBox(height: 6),
                    Text(order.itemsSummary.isEmpty ? order.summaryText : order.itemsSummary,
                      style: const TextStyle(color: DughryColors.textLight, height: 1.5)),
                    const SizedBox(height: 5),
                    Text('العميل: ${order.customerFullName} • ${order.customerPhone}',
                      style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
                    Text('العنوان: ${order.governorateAr} - ${order.addressText}',
                      style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
                    if (order.serviceScheduledAt != null)
                      Text(
                        'الموعد المطلوب: ${order.serviceScheduledAt!.toLocal().toString().substring(0, 16)} • ${_professionalServiceModeLabel(order.serviceMode)}' +
                        (order.serviceNotes.isEmpty ? '' : '\nملاحظات العميل: ${order.serviceNotes}'),
                        style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800)),
                    if (order.isProfessionalService)
                      Text('حالة الحجز: ${DughryProfessionalServiceFlow.bookingStatusLabel(order.serviceBookingStatus)}',
                        style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800)),
                    Text(
                      order.paymentStatus == 'confirmed'
                          ? 'الدفع: تم تأكيده من العميل والتاجر'
                          : order.customerPaidAt != null && order.merchantPaidAt == null
                              ? 'الدفع: العميل أكد الدفع — أكد التحصيل بعد استلام المبلغ'
                              : order.merchantPaidAt != null && order.customerPaidAt == null
                                  ? 'الدفع: أكدت التحصيل — بانتظار تأكيد العميل'
                                  : 'الدفع: بانتظار تأكيد الطرفين',
                      style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Expanded(child: Text(order.statusText,
                          style: const TextStyle(color: DughryColors.goldBright,
                            fontWeight: FontWeight.w800))),
                        Text('${order.totalAmount.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(color: DughryColors.textLight,
                            fontWeight: FontWeight.w900)),
                      ],
                    ),
                    if (isFinancialStatementProvider) ...[
                      const SizedBox(height: 5),
                      Text('قيمة الخدمة: ${order.totalAmount.toStringAsFixed(2)} ج.م • نسبة دوجري: ${order.commissionRate.toStringAsFixed(2)}% • عمولة دوجري: ${order.commissionAmount.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(color: DughryColors.goldBright, fontSize: 11,
                          fontWeight: FontWeight.w800)),
                    ],
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 6, children: _actions(order)),
                  ],
                ),
              )),
          ],
        ),
      ),
    );
  }
}

class _ProviderCatalogPanel extends StatefulWidget {
  final UserRoleType role;
  const _ProviderCatalogPanel({required this.role});
  @override
  State<_ProviderCatalogPanel> createState() => _ProviderCatalogPanelState();
}

class _ProviderCatalogPanelState extends State<_ProviderCatalogPanel> {
  static const List<Map<String, String>> _supermarketStarterProducts = [
    {'name':'أرز أبيض 1 كيلو','group':'الحبوب والأرز','unit':'للكيلو'},
    {'name':'أرز مصري 1 كيلو','group':'الحبوب والأرز','unit':'للكيلو'},
    {'name':'مكرونة 400 جرام','group':'المكرونة والحبوب','unit':'للعبوة'},
    {'name':'مكرونة 1 كيلو','group':'المكرونة والحبوب','unit':'للكيلو'},
    {'name':'دقيق أبيض 1 كيلو','group':'الدقيق والمخبوزات','unit':'للكيلو'},
    {'name':'سكر أبيض 1 كيلو','group':'السكر والمحليات','unit':'للكيلو'},
    {'name':'ملح طعام 1 كيلو','group':'التوابل والملح','unit':'للكيلو'},
    {'name':'عدس أصفر 1 كيلو','group':'البقوليات','unit':'للكيلو'},
    {'name':'فول تدميس 1 كيلو','group':'البقوليات','unit':'للكيلو'},
    {'name':'فاصوليا بيضاء 1 كيلو','group':'البقوليات','unit':'للكيلو'},
    {'name':'حمص 1 كيلو','group':'البقوليات','unit':'للكيلو'},
    {'name':'زيت عباد الشمس 1 لتر','group':'الزيوت والسمن','unit':'للتر'},
    {'name':'زيت ذرة 1 لتر','group':'الزيوت والسمن','unit':'للتر'},
    {'name':'سمن نباتي 700 جرام','group':'الزيوت والسمن','unit':'للعبوة'},
    {'name':'زبدة 200 جرام','group':'الزيوت والسمن','unit':'للعبوة'},
    {'name':'شاي أسود 250 جرام','group':'الشاي والقهوة','unit':'للعبوة'},
    {'name':'قهوة مطحونة 100 جرام','group':'الشاي والقهوة','unit':'للعبوة'},
    {'name':'نسكافيه 100 جرام','group':'الشاي والقهوة','unit':'للعبوة'},
    {'name':'لبن كامل الدسم 1 لتر','group':'الألبان والجبن','unit':'للعبوة'},
    {'name':'لبن نصف دسم 1 لتر','group':'الألبان والجبن','unit':'للعبوة'},
    {'name':'زبادي 105 جرام','group':'الألبان والجبن','unit':'للعلبة'},
    {'name':'جبنة بيضاء 500 جرام','group':'الألبان والجبن','unit':'للعبوة'},
    {'name':'جبنة رومي 250 جرام','group':'الألبان والجبن','unit':'للعبوة'},
    {'name':'جبنة مثلثات','group':'الألبان والجبن','unit':'للعبوة'},
    {'name':'بيض 30 قطعة','group':'الألبان والبيض','unit':'للكرتونة'},
    {'name':'بيض 15 قطعة','group':'الألبان والبيض','unit':'للعبوة'},
    {'name':'مياه معدنية 1.5 لتر','group':'المياه والمشروبات','unit':'للزجاجة'},
    {'name':'مياه معدنية 600 مل','group':'المياه والمشروبات','unit':'للزجاجة'},
    {'name':'مشروب غازي 1 لتر','group':'المياه والمشروبات','unit':'للزجاجة'},
    {'name':'عصير 1 لتر','group':'العصائر','unit':'للعبوة'},
    {'name':'عصير صغير 200 مل','group':'العصائر','unit':'للعبوة'},
    {'name':'صلصة طماطم 300 جرام','group':'المعلبات','unit':'للعبوة'},
    {'name':'تونة 140 جرام','group':'المعلبات','unit':'للعلبة'},
    {'name':'فول مدمس معلب 400 جرام','group':'المعلبات','unit':'للعلبة'},
    {'name':'ذرة حلوة معلبة 340 جرام','group':'المعلبات','unit':'للعلبة'},
    {'name':'مربى 400 جرام','group':'المعلبات','unit':'للبرطمان'},
    {'name':'عسل أسود 500 جرام','group':'المعلبات والمحليات','unit':'للعبوة'},
    {'name':'بسكويت سادة','group':'البسكويت والحلويات','unit':'للعبوة'},
    {'name':'بسكويت ويفر','group':'البسكويت والحلويات','unit':'للعبوة'},
    {'name':'شوكولاتة','group':'البسكويت والحلويات','unit':'للقطعة'},
    {'name':'شيبسي صغير','group':'التسالي والمقرمشات','unit':'للكيس'},
    {'name':'لب وسوداني 100 جرام','group':'التسالي والمقرمشات','unit':'للعبوة'},
    {'name':'خبز بلدي','group':'المخبوزات','unit':'للرغيف'},
    {'name':'توست أبيض','group':'المخبوزات','unit':'للعبوة'},
    {'name':'مناديل ورقية','group':'الورقيات','unit':'للعبوة'},
    {'name':'مناديل مطبخ','group':'الورقيات','unit':'للرول'},
    {'name':'ورق تواليت','group':'الورقيات','unit':'للعبوة'},
    {'name':'سائل غسيل أطباق 1 لتر','group':'المنظفات','unit':'للعبوة'},
    {'name':'مسحوق غسيل 2.5 كيلو','group':'المنظفات','unit':'للعبوة'},
    {'name':'مطهر أرضيات 1 لتر','group':'المنظفات','unit':'للعبوة'},
    {'name':'كلور 1 لتر','group':'المنظفات','unit':'للعبوة'},
    {'name':'صابون استحمام','group':'العناية الشخصية','unit':'للقطعة'},
    {'name':'شامبو 400 مل','group':'العناية الشخصية','unit':'للعبوة'},
    {'name':'معجون أسنان','group':'العناية الشخصية','unit':'للعبوة'},
    {'name':'فرشاة أسنان','group':'العناية الشخصية','unit':'للقطعة'},
    {'name':'حفاضات أطفال','group':'مستلزمات الأطفال','unit':'للعبوة'},
    {'name':'مناديل مبللة للأطفال','group':'مستلزمات الأطفال','unit':'للعبوة'},
    {'name':'أكياس قمامة','group':'مستلزمات المنزل','unit':'للرول'},
    {'name':'أعواد ثقاب','group':'مستلزمات المنزل','unit':'للعلبة'},
    {'name':'بطاريات AA','group':'مستلزمات المنزل','unit':'للعبوة'},
    {'name':'خل أبيض 1 لتر','group':'الخل والتوابل','unit':'للعبوة'},
    {'name':'فلفل أسود 50 جرام','group':'الخل والتوابل','unit':'للعبوة'},
    {'name':'كمون 50 جرام','group':'الخل والتوابل','unit':'للعبوة'},
  ];

  String? _providerId;
  String _categoryKey = '';
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null) { if (mounted) setState(() { _loading = false; _providerId = null; }); return; }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final applications = await dughrySupabase.from('registration_requests')
          .select('id,role,provider_type')
          .eq('user_id', user.id)
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .limit(100);
      String? providerId;
      Map<String, dynamic>? directory;
      for (final raw in applications as List) {
        final application = Map<String, dynamic>.from(raw as Map);
        final candidateId = application['id'] as String?;
        if (candidateId == null) continue;
        final candidateDirectory = await dughrySupabase.from('provider_directory')
            .select('category_key')
            .eq('provider_id', candidateId)
            .maybeSingle();
        final resolved = UserRoleType.fromProviderRecord(
          providerType: application['provider_type'] as String?,
          storedRole: application['role'] as String?,
          categoryKey: candidateDirectory?['category_key'] as String?,
        );
        if (resolved == widget.role) {
          providerId = candidateId;
          directory = candidateDirectory;
          break;
        }
      }
      if (providerId == null) {
        if (mounted) setState(() { _providerId = null; _items = []; _loading = false; });
        return;
      }
      final categoryKey = directory?['category_key'] as String? ?? widget.role.categoryKey;
      var rows = await dughrySupabase.from('provider_catalog_items')
          .select('id,name,price,unit_label,status,description,image_url')
          .eq('provider_id', providerId).order('created_at', ascending: false);
      if (widget.role == UserRoleType.supermarketOwner) {
        // Keep the supermarket catalogue isolated from any other provider category.
        rows = await dughrySupabase.from('provider_catalog_items')
            .select('id,name,price,unit_label,status,description,image_url')
            .eq('provider_id', providerId)
            .eq('category_key', 'supermarkets')
            .order('created_at', ascending: false);
        final existingNames = (rows as List)
            .map((row) => (row as Map)['name']?.toString().trim().toLowerCase() ?? '')
            .toSet();
        final missingProducts = _supermarketStarterProducts.where((product) =>
            !existingNames.contains(product['name']!.trim().toLowerCase())).map((product) => {
              'provider_id': providerId,
              'category_key': 'supermarkets',
              'name': product['name'],
              'description': product['group'],
              'price': 0,
              'unit_label': product['unit'],
              'status': 'sold',
            }).toList();
        if (missingProducts.isNotEmpty) {
          await dughrySupabase.from('provider_catalog_items').insert(missingProducts);
          rows = await dughrySupabase.from('provider_catalog_items')
              .select('id,name,price,unit_label,status,description,image_url')
              .eq('provider_id', providerId)
              .eq('category_key', 'supermarkets')
              .order('created_at', ascending: false);
        }
      }
      if (mounted) setState(() {
        _providerId = providerId;
        _categoryKey = categoryKey;
        _items = (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() { _loading = false; _error = 'تعذر تحميل قائمة منتجاتك: $error'; });
    }
  }

  Future<void> _editTransportPricing() async {
    Map<String, dynamic>? current;
    for (final item in _items) {
      if (item['name'] == 'تسعيرة النقل' || item['name'] == 'خدمة نقل') {
        current = item;
        break;
      }
    }
    if (current == null && _items.isNotEmpty) current = _items.first;
    final price = TextEditingController(
      text: (current?['price'] as num?)?.toString() ?? '',
    );
    final distance = TextEditingController(
      text: (current?['description'] as String? ?? '')
          .replaceFirst('المسافة المتاحة:', '')
          .replaceFirst('كم', '')
          .trim(),
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFFFFFDF7),
        title: const Text(
          'سعر المشوار والمسافة',
          style: TextStyle(color: Color(0xFF123B32), fontWeight: FontWeight.w900),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Color(0xFF1B3029)),
              decoration: const InputDecoration(
                labelText: 'سعر المشوار بالجنيه',
                filled: true,
                fillColor: Color(0xFFFFFDF7),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: distance,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Color(0xFF1B3029)),
              decoration: const InputDecoration(
                labelText: 'المسافة المتاحة بالكيلومتر',
                filled: true,
                fillColor: Color(0xFFFFFDF7),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'يمكنك تعديل السعر والمسافة بنفسك. باقي بياناتك ومركبتك لا تتغير إلا بعد موافقة الإدارة.',
              style: TextStyle(color: Color(0xFF5E665E), fontSize: 11),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final parsedPrice = double.tryParse(price.text.trim().replaceAll(',', '.'));
              final parsedDistance = double.tryParse(distance.text.trim().replaceAll(',', '.'));
              if (parsedPrice == null || parsedPrice <= 0 ||
                  parsedDistance == null || parsedDistance <= 0) return;
              Navigator.pop(dialogContext, true);
            },
            child: const Text('حفظ السعر والمسافة'),
          ),
        ],
      ),
    );
    if (saved == true && _providerId != null) {
      try {
        final parsedPrice = double.parse(price.text.trim().replaceAll(',', '.'));
        final parsedDistance = double.parse(distance.text.trim().replaceAll(',', '.'));
        final description = 'المسافة المتاحة: ${parsedDistance.toStringAsFixed(parsedDistance == parsedDistance.roundToDouble() ? 0 : 2)} كم';
        if (current == null) {
          await dughrySupabase.from('provider_catalog_items').insert({
            'provider_id': _providerId,
            'name': 'خدمة نقل',
            'description': description,
            'category_key': _categoryKey,
            'price': parsedPrice,
            'unit_label': 'لكل مشوار حتى ${parsedDistance.toStringAsFixed(parsedDistance == parsedDistance.roundToDouble() ? 0 : 2)} كم',
            'status': 'active',
          });
        } else {
          await dughrySupabase.from('provider_catalog_items')
              .update({
                'price': parsedPrice,
                'description': description,
                'unit_label': 'لكل مشوار حتى ${parsedDistance.toStringAsFixed(parsedDistance == parsedDistance.roundToDouble() ? 0 : 2)} كم',
              })
              .eq('id', current['id'] as String)
              .eq('provider_id', _providerId!);
        }
        await _refresh();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم حفظ سعر المشوار والمسافة مباشرة دون انتظار موافقة الإدارة.')),
          );
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تعذر حفظ السعر والمسافة: $error')),
          );
        }
      }
    }
    price.dispose();
    distance.dispose();
  }

  Future<void> _addItem() async {
    final name = TextEditingController();
    final price = TextEditingController();
    final unit = TextEditingController(text: widget.role.defaultUnitLabel);
    final description = TextEditingController();
    XFile? pickedImage;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: Text('إضافة ${widget.role.catalogItemLabel} جديد', style: const TextStyle(color: DughryColors.goldBright)),
        content: SingleChildScrollView(child: StatefulBuilder(
          builder: (dialogContext, setDialogState) => Column(mainAxisSize: MainAxisSize.min, children: [
          OutlinedButton.icon(
            onPressed: () async {
              final file = await ImagePicker().pickImage(
                source: ImageSource.gallery, imageQuality: 82, maxWidth: 1400,
              );
              if (file != null) setDialogState(() => pickedImage = file);
            },
            icon: const Icon(Icons.add_photo_alternate_rounded),
            label: Text(pickedImage == null ? 'إضافة صورة للصنف' : 'تغيير صورة الصنف'),
          ),
          if (pickedImage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(File(pickedImage!.path), height: 110, fit: BoxFit.cover),
              ),
            ),
          TextField(controller: name, decoration: InputDecoration(labelText: 'اسم ${widget.role.catalogItemLabel}')) ,
          TextField(
            controller: price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'السعر بالجنيه',
              helperText: widget.role == UserRoleType.supermarketOwner
                  ? 'اتركه فارغًا أو اكتب صفرًا إذا لم يتوفر'
                  : null,
            ),
          ),
          TextField(controller: unit, decoration: InputDecoration(labelText: 'وحدة ${widget.role.catalogItemLabel}')) ,
          TextField(controller: description, maxLines: 2, decoration: InputDecoration(labelText: widget.role == UserRoleType.clothingShopOwner ? 'المقاسات والألوان والتفاصيل (اختياري)' : 'وصف مختصر (اختياري)')) ,
        ]))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () {
            final isSupermarket = widget.role == UserRoleType.supermarketOwner;
            final rawPrice = price.text.trim().replaceAll(',', '.');
            final parsed = isSupermarket && rawPrice.isEmpty
                ? 0.0
                : double.tryParse(rawPrice);
            if (name.text.trim().isEmpty ||
                parsed == null ||
                !parsed.isFinite ||
                parsed < 0 ||
                (!isSupermarket && parsed <= 0)) return;
            Navigator.pop(dialogContext, true);
          }, child: const Text('حفظ الصنف')),
        ],
      ),
    );
    if (saved == true && _providerId != null) {
      final rawPrice = price.text.trim().replaceAll(',', '.');
      final parsed = widget.role == UserRoleType.supermarketOwner && rawPrice.isEmpty
          ? 0.0
          : double.parse(rawPrice);
      try {
        final user = dughrySupabase.auth.currentUser;
        if (user == null) throw StateError('انتهت جلسة التاجر. سجل الدخول مرة أخرى.');
        String? imageUrl;
        if (pickedImage != null) {
          final extension = pickedImage!.path.toLowerCase().split('.').last;
          final mimeType = extension == 'png' ? 'image/png' : 'image/jpeg';
          final objectPath = '${user.id}/catalog/${DateTime.now().microsecondsSinceEpoch}.${extension == 'png' ? 'png' : 'jpg'}';
          final bytes = await File(pickedImage!.path).readAsBytes();
          await dughrySupabase.storage.from('market-listings').uploadBinary(
            objectPath, bytes, fileOptions: FileOptions(contentType: mimeType),
          );
          imageUrl = dughrySupabase.storage.from('market-listings').getPublicUrl(objectPath);
        }
        await dughrySupabase.from('provider_catalog_items').insert({
          'provider_id': _providerId,
          'name': name.text.trim(),
          'description': description.text.trim(),
          'category_key': _categoryKey,
          'price': parsed,
          'unit_label': unit.text.trim().isEmpty ? widget.role.defaultUnitLabel : unit.text.trim(),
          'image_url': imageUrl,
          'status': widget.role == UserRoleType.supermarketOwner && parsed == 0
              ? 'sold'
              : 'active',
        });
        await _refresh();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حفظ ${widget.role.catalogItemLabel} وسعره في مساحة دوجري الخاصة بك.')));
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ الصنف: $error')));
      }
    }
    name.dispose(); price.dispose(); unit.dispose(); description.dispose();
  }

  Future<void> _editItem(Map<String, dynamic> item) async {
    if (widget.role == UserRoleType.supermarketOwner) {
      final priceController = TextEditingController(
        text: ((item['price'] as num?)?.toDouble() ?? 0) > 0
            ? (item['price'] as num).toString()
            : '',
      );
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: Text(item['name']?.toString() ?? 'تعديل سعر المنتج',
              style: const TextStyle(color: DughryColors.goldBright)),
          content: TextField(
            controller: priceController,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'السعر بالجنيه',
              hintText: 'اتركه فارغًا أو اكتب صفرًا إذا لم يتوفر',
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('حفظ')),
          ],
        ),
      );
      if (saved == true && _providerId != null) {
        final rawPrice = priceController.text.trim().replaceAll(',', '.');
        final parsed = rawPrice.isEmpty ? 0.0 : double.tryParse(rawPrice);
        if (parsed == null || !parsed.isFinite || parsed < 0) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('أدخل سعرًا صحيحًا أو اتركه فارغًا لعدم التوفر.')));
        } else {
          try {
            await dughrySupabase.from('provider_catalog_items').update({
              'price': parsed,
              'status': parsed > 0 ? 'active' : 'sold',
            }).eq('id', item['id'] as String).eq('provider_id', _providerId!);
            await _refresh();
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(parsed > 0
                  ? 'تم حفظ السعر وإتاحة المنتج للعملاء.'
                  : 'تم تسجيل المنتج غير متوفر ولن يظهر للعملاء.')));
          } catch (error) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('تعذر حفظ سعر المنتج: $error')));
          }
        }
      }
      priceController.dispose();
      return;
    }
    final name = TextEditingController(text: item['name'] as String? ?? '');
    final price = TextEditingController(text: (item['price'] as num?)?.toString() ?? '');
    final unit = TextEditingController(text: item['unit_label'] as String? ?? widget.role.defaultUnitLabel);
    final description = TextEditingController(text: item['description'] as String? ?? '');
    var status = item['status'] as String? ?? 'active';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('تعديل المنتج أو الخدمة', style: TextStyle(color: DughryColors.goldBright)),
        content: StatefulBuilder(builder: (dialogContext, setDialogState) => SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'الاسم')),
            TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'السعر بالجنيه')),
            TextField(controller: unit, decoration: const InputDecoration(labelText: 'وحدة السعر')),
            TextField(controller: description, maxLines: 2, decoration: InputDecoration(labelText: widget.role == UserRoleType.clothingShopOwner ? 'المقاسات والألوان والتفاصيل' : 'الوصف')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: status,
              decoration: const InputDecoration(labelText: 'حالة العرض'),
              items: const [
                DropdownMenuItem(value: 'active', child: Text('متاح للعملاء')),
                DropdownMenuItem(value: 'sold', child: Text('غير متاح / تم البيع')),
                DropdownMenuItem(value: 'suspended', child: Text('موقوف مؤقتاً')),
              ],
              onChanged: (value) { if (value != null) setDialogState(() => status = value); },
            ),
          ]),
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () {
            final parsed = double.tryParse(price.text.trim().replaceAll(',', '.'));
            if (name.text.trim().isEmpty || parsed == null || parsed <= 0) return;
            Navigator.pop(dialogContext, true);
          }, child: const Text('حفظ التعديل')),
        ],
      ),
    );
    if (saved == true && _providerId != null) {
      try {
        final parsed = double.parse(price.text.trim().replaceAll(',', '.'));
        await dughrySupabase.from('provider_catalog_items').update({
          'name': name.text.trim(),
          'price': parsed,
          'unit_label': unit.text.trim().isEmpty ? widget.role.defaultUnitLabel : unit.text.trim(),
          'description': description.text.trim(),
          'status': status,
        }).eq('id', item['id'] as String).eq('provider_id', _providerId!);
        await _refresh();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث المنتج أو الخدمة والسعر والحالة.')));
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحديث المنتج أو الخدمة: $error')));
      }
    }
    name.dispose(); price.dispose(); unit.dispose(); description.dispose();
  }

  Future<void> _deleteItem(String id) async {
    try {
      await dughrySupabase.from('provider_catalog_items').delete().eq('id', id).eq('provider_id', _providerId!);
      await _refresh();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حذف الصنف: $error')));
    }
  }

  @override
  void didUpdateWidget(covariant _ProviderCatalogPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.role != widget.role) {
      _providerId = null;
      _categoryKey = '';
      _items = [];
      _loading = true;
      _error = null;
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Card(child: Padding(padding: EdgeInsets.all(14), child: Center(child: CircularProgressIndicator())));
    if (_error != null) return Card(
      color: widget.role == UserRoleType.transportProvider ? const Color(0xFFFFFDF7) : null,
      child: ListTile(
        title: const Text('مساحتك الخاصة'),
        subtitle: Text(_error!, style: TextStyle(color: widget.role == UserRoleType.transportProvider ? const Color(0xFF1B3029) : null)),
        trailing: IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
      ),
    );
    if (_providerId == null) {
      return Card(
        color: widget.role == UserRoleType.transportProvider ? const Color(0xFFFFFDF7) : DughryColors.royalNavyCard,
        child: ListTile(
          title: Text('مساحتك الخاصة', style: TextStyle(color: widget.role == UserRoleType.transportProvider ? const Color(0xFF123B32) : null)),
          subtitle: Text('ستظهر بعد اعتماد حساب مقدم الخدمة. اضغط تحديث بعد وصول الموافقة.', style: TextStyle(color: widget.role == UserRoleType.transportProvider ? const Color(0xFF1B3029) : null)),
          trailing: IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, color: DughryColors.goldBright),
            tooltip: 'تحديث حالة الحساب',
          ),
        ),
      );
    }
    if (widget.role == UserRoleType.supermarketOwner) {
      final available = _items.where((item) =>
          item['status'] == 'active' && ((item['price'] as num?)?.toDouble() ?? 0) > 0).length;
      final grouped = <String, List<Map<String, dynamic>>>{};
      for (final item in _items) {
        final group = item['description']?.toString().trim().isNotEmpty == true
            ? item['description'].toString() : 'منتجات أخرى';
        (grouped[group] ??= []).add(item);
      }
      return Card(
        color: DughryColors.beigeSurface,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Expanded(child: Text('قائمة السوبر ماركت الجاهزة',
                  style: TextStyle(color: DughryColors.goldBright,
                      fontWeight: FontWeight.w900, fontSize: 16))),
              IconButton(onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded, color: DughryColors.goldBright)),
              IconButton(onPressed: _addItem,
                  icon: const Icon(Icons.add_circle_rounded, color: DughryColors.goldBright),
                  tooltip: 'إضافة منتج غير موجود'),
            ]),
            Text('منتجات جاهزة: ${_items.length} • المتاح عندك: $available',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
            const SizedBox(height: 5),
            const Text('اكتب سعر المنتج فقط. السعر الفارغ أو صفر يعني غير متوفر ولن يظهر للعميل.',
                style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
            const SizedBox(height: 10),
            ...grouped.entries.map((entry) => ExpansionTile(
              initiallyExpanded: true,
              tilePadding: EdgeInsets.zero,
              title: Text(entry.key, style: const TextStyle(
                  color: DughryColors.royalNavyDeep, fontWeight: FontWeight.w900)),
              children: entry.value.map((item) {
                final price = (item['price'] as num?)?.toDouble() ?? 0;
                final isAvailable = item['status'] == 'active' && price > 0;
                return ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                  title: Text(item['name']?.toString() ?? 'منتج',
                      style: const TextStyle(color: DughryColors.inkText,
                          fontWeight: FontWeight.w800)),
                  subtitle: Text(item['unit_label']?.toString() ?? 'للقطعة',
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                  trailing: SizedBox(
                    width: 112,
                    child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Expanded(child: Text(isAvailable
                          ? '${price.toStringAsFixed(2)} ج.م'
                          : 'غير متوفر',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: isAvailable ? const Color(0xFF287A58) : Colors.deepOrange,
                            fontSize: 10, fontWeight: FontWeight.w800))),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _editItem(item),
                        icon: const Icon(Icons.edit_outlined, color: DughryColors.goldBright),
                        tooltip: 'تعديل السعر أو التوفر',
                      ),
                    ]),
                  ),
                );
              }).toList(),
            )),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: _addItem,
                icon: const Icon(Icons.add), label: const Text('إضافة منتج غير موجود في القائمة')),
          ]),
        ),
      );
    }
    if (widget.role == UserRoleType.transportProvider) {
      Map<String, dynamic>? pricing;
      for (final item in _items) {
        if (item['name'] == 'تسعيرة النقل' || item['name'] == 'خدمة نقل') {
          pricing = item;
          break;
        }
      }
      if (pricing == null && _items.isNotEmpty) pricing = _items.first;
      return Card(
        color: const Color(0xFFFFFDF7),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'إدارة نشاط النقل',
                style: TextStyle(color: Color(0xFF123B32), fontWeight: FontWeight.w900, fontSize: 16),
              ),
              const SizedBox(height: 8),
              if (pricing == null)
                const Text(
                  'حدد سعر المشوار والمسافة المتاحة حتى تظهر التسعيرة للعملاء.',
                  style: TextStyle(color: Color(0xFF1B3029)),
                )
              else ...[
                Text(
                  'السعر: ${(pricing['price'] as num).toStringAsFixed(2)} جنيه لكل مشوار',
                  style: const TextStyle(color: Color(0xFF1B3029), fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  pricing['description'] as String? ?? '',
                  style: const TextStyle(color: Color(0xFF5E665E)),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _editTransportPricing,
                icon: const Icon(Icons.price_change_rounded),
                label: Text(pricing == null ? 'تحديد السعر والمسافة' : 'تعديل السعر والمسافة'),
              ),
              const SizedBox(height: 6),
              const Text(
                'هذه هي البيانات الوحيدة التي تعدلها مباشرة. تغيير الاسم أو الصورة أو بيانات المركبة والرخص والمعلومات الأساسية يحتاج موافقة الإدارة.',
                style: TextStyle(color: Color(0xFF5E665E), fontSize: 11),
              ),
            ],
          ),
        ),
      );
    }
    return Card(color: DughryColors.beigeSurface, child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text('إدارة المنتجات والخدمات — ${widget.role.labelAr}', style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 15))),
        IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
        IconButton(onPressed: _addItem, icon: const Icon(Icons.add_circle_rounded, color: DughryColors.goldBright), tooltip: 'إضافة صنف'),
      ]),
      if (_items.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('أضف أول ${widget.role.catalogItemLabel} وسعره حتى يظهر للعملاء في القسم.', style: const TextStyle(color: DughryColors.inkText)))
      else ..._items.map((item) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: item['image_url'] == null || (item['image_url'] as String).isEmpty
            ? const CircleAvatar(child: Icon(Icons.shopping_bag_rounded))
            : ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(item['image_url'] as String, width: 52, height: 52, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const CircleAvatar(child: Icon(Icons.broken_image_outlined))),
              ),
        title: Text(item['name'] as String? ?? 'صنف', style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
        subtitle: Text('${(item['price'] as num).toStringAsFixed(2)} ج.م • ${item['unit_label'] ?? 'لكل قطعة'} • ${item['status']}', style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
        trailing: Wrap(spacing: 2, children: [
          IconButton(onPressed: () => _editItem(item), icon: const Icon(Icons.edit_outlined, color: DughryColors.goldBright), tooltip: 'تعديل السعر والبيانات والحالة'),
          IconButton(onPressed: () => _deleteItem(item['id'] as String), icon: const Icon(Icons.delete_outline_rounded, color: DughryColors.crimsonRed), tooltip: 'حذف'),
        ]),
      )),
    ])));
  }
}
class _AdminPreviewPanel extends StatefulWidget {
  final VoidCallback onLogout;
  const _AdminPreviewPanel({required this.onLogout});

  @override
  State<_AdminPreviewPanel> createState() => _AdminPreviewPanelState();
}

class _AdminPreviewPanelState extends State<_AdminPreviewPanel> {
  String _areaGovId = 'cairo';
  String _selectedAdminSection = 'home';
  bool _loadingRemoteRequests = true;
  String? _remoteRequestsError;
  final TextEditingController _areaSearchController = TextEditingController();
  bool _loadingCustomers = false;
  String? _customersError;
  List<Map<String, dynamic>> _customers = [];
  final TextEditingController _customerSearchController = TextEditingController();
  String _customerSearchTerm = '';
  String _customerStatusFilter = 'all';
  bool _hasMoreCustomers = false;
  bool _loadingMoreCustomers = false;
  int _customerLoadRequestId = 0;
  static const int _customerPageSize = 20;
  List<Map<String, dynamic>> _pendingProfileChanges = [];
  bool _loadingRemoteOrders = false;
  String? _remoteOrdersError;
  final Set<String> _restaurantOrderIds = {};
  bool _loadingMonitoring = false;
  String? _monitoringError;
  List<Map<String, dynamic>> _monitoringOrders = [];
  final Map<String, String> _monitoringProviderNames = {};
  final TextEditingController _providerSearchController = TextEditingController();
  String _providerRoleFilter = 'all';
  String _providerStatusFilter = 'all';
  int _providerVisibleLimit = 20;
  final Set<String> _providerStatusUpdatingIds = {};

  @override
  void initState() {
    super.initState();
    DughryNotificationStore.items.addListener(_handleAdminNotificationsChanged);
    _loadRemoteRequests();
  }

  void _handleAdminNotificationsChanged() {
    if (!mounted || DughryPortalStore.isAdminPreviewSession) return;
    unawaited(_loadRemoteRequests());
    if (_selectedAdminSection == 'monitoring') unawaited(_loadMonitoringData());
  }

  Future<void> _loadRemoteRequests() async {
    if (DughryPortalStore.isAdminPreviewSession) {
      if (mounted) {
        setState(() {
          _loadingRemoteRequests = false;
          _remoteRequestsError = null;
        });
      }
      return;
    }
    try {
      await DughryPortalStore.refreshRemoteRequests();
      await DughryMarketplaceStore.refreshRemoteAdminListings();
      await DughryAppStateStore.refreshRemoteOrders();
      await _loadCustomers();
      if (DughryPortalStore.isAdminAuthenticated) {
        final changes = await dughryAdminSupabase
            .from('provider_profile_change_requests')
            .select('id,provider_request_id,provider_user_id,requested_changes,submitted_at')
            .eq('status', 'pending')
            .order('submitted_at', ascending: false);
        final generalProviderIds = DughryPortalStore.records
            .where((record) => record.role.isProvider)
            .map((record) => record.id)
            .toSet();
        _pendingProfileChanges = (changes as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .where((row) => generalProviderIds.contains(
                row['provider_request_id'] as String? ?? ''))
            .toList();
      }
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

  Future<void> _refreshAdminOrders() async {
    if (DughryPortalStore.isAdminPreviewSession || !DughryPortalStore.isAdminAuthenticated) return;
    if (mounted) setState(() { _loadingRemoteOrders = true; _remoteOrdersError = null; });
    try {
      await DughryAppStateStore.refreshRemoteOrders();
      final restaurantItems = await dughryAdminSupabase
          .from('customer_order_items')
          .select('order_id')
          .eq('category_id', 'restaurants');
      _restaurantOrderIds
        ..clear()
        ..addAll((restaurantItems as List)
            .map((row) => (row as Map)['order_id']?.toString() ?? '')
            .where((id) => id.isNotEmpty));
      if (mounted) setState(() { _loadingRemoteOrders = false; _remoteOrdersError = null; });
    } catch (error) {
      if (mounted) setState(() {
        _loadingRemoteOrders = false;
        _remoteOrdersError = 'تعذر تحديث الطلبات من الخادم: $error';
      });
    }
  }

  Future<void> _loadMonitoringData() async {
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) {
      if (mounted) setState(() {
        _monitoringError = 'المتابعة الحقيقية تحتاج تسجيل الدخول بحساب الإدارة المتصل بالخادم.';
        _loadingMonitoring = false;
      });
      return;
    }
    if (mounted) setState(() { _loadingMonitoring = true; _monitoringError = null; });
    try {
      final rows = await dughryAdminSupabase
          .from('customer_orders')
          .select('order_id,created_at,customer_full_name,customer_phone,summary_text,total_amount,status_text,admin_approval_status,provider_confirmation_status,preparation_status,delivery_status,payment_status,customer_paid_at,merchant_paid_at,customer_received_at,assigned_provider_id,commission_rate,commission_amount,dughry_commission_received_amount,dughry_commission_received_at,dughry_commission_receipt_note')
          .order('created_at', ascending: false)
          .limit(500);
      final parsed = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      final restaurantItems = await dughryAdminSupabase
          .from('customer_order_items')
          .select('order_id')
          .eq('category_id', 'restaurants');
      final restaurantOrderIds = (restaurantItems as List)
          .map((row) => (row as Map)['order_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty).toSet();
      final providerIds = parsed
          .map((row) => row['assigned_provider_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty).toSet().toList();
      final names = <String, String>{};
      if (providerIds.isNotEmpty) {
        final providers = await dughryAdminSupabase
            .from('provider_directory')
            .select('provider_id,display_name')
            .inFilter('provider_id', providerIds);
        for (final raw in providers as List) {
          final row = Map<String, dynamic>.from(raw as Map);
          final id = row['provider_id']?.toString() ?? '';
          if (id.isNotEmpty) names[id] = row['display_name']?.toString() ?? 'مقدم خدمة';
        }
      }
      if (!mounted) return;
      setState(() {
        _monitoringOrders = parsed;
        _restaurantOrderIds
          ..clear()
          ..addAll(restaurantOrderIds);
        _monitoringProviderNames
          ..clear()
          ..addAll(names);
        _loadingMonitoring = false;
        _monitoringError = null;
      });
    } catch (error) {
      if (mounted) setState(() {
        _loadingMonitoring = false;
        _monitoringError = 'تعذر تحميل لوحة المتابعة: $error';
      });
    }
  }

  Future<void> _recordCommissionReceipt(Map<String, dynamic> order) async {
    final expected = (order['commission_amount'] as num?)?.toDouble() ?? 0;
    final alreadyReceived = (order['dughry_commission_received_amount'] as num?)?.toDouble() ?? 0;
    final remaining = (expected - alreadyReceived).clamp(0, double.infinity).toDouble();
    if (remaining <= 0) return;
    final amountController = TextEditingController(text: remaining.toStringAsFixed(2));
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('تسجيل تحصيل عمولة دوجري',
          style: TextStyle(color: DughryColors.inkText)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('الطلب: ${order['order_id']}\nالمتبقي لدوجري: ${remaining.toStringAsFixed(2)} ج.م',
            style: const TextStyle(color: DughryColors.inkText)),
          const SizedBox(height: 10),
          TextField(
            controller: amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'المبلغ الذي استلمته دوجري (ج.م)'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: noteController,
            decoration: const InputDecoration(labelText: 'ملاحظة أو رقم إيصال (اختياري)'),
          ),
          const SizedBox(height: 8),
          const Text('سجّل المبلغ بعد استلامه فعليًا فقط. يمكن تسجيل دفعات جزئية.',
            style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد التحصيل')),
        ],
      ),
    );
    if (confirmed != true) {
      amountController.dispose();
      noteController.dispose();
      return;
    }
    try {
      final amount = double.parse(amountController.text.trim());
      if (amount <= 0 || amount > remaining + 0.001) {
        throw FormatException('أدخل مبلغًا أكبر من صفر ولا يتجاوز المتبقي.');
      }
      final totalReceived = alreadyReceived + amount;
      final note = noteController.text.trim();
      final updated = await dughryAdminSupabase
          .from('customer_orders')
          .update({
            'dughry_commission_received_amount': totalReceived,
            'dughry_commission_received_at': DateTime.now().toUtc().toIso8601String(),
            'dughry_commission_receipt_note': note.isEmpty ? null : note,
          })
          .eq('order_id', order['order_id'].toString())
          .select('order_id');
      if ((updated as List).isEmpty) throw StateError('لم يؤكد الخادم تسجيل التحصيل.');
      await _loadMonitoringData();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تسجيل مبلغ عمولة دوجري على الطلب.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تسجيل التحصيل: $error')),
      );
    } finally {
      amountController.dispose();
      noteController.dispose();
    }
  }

  Widget _buildMonitoringPanel() {
    final orders = _monitoringOrders;
    double value(Map<String, dynamic> row, String key) =>
        (row[key] as num?)?.toDouble() ?? 0;
    final commissionOrders = orders.where((row) {
      final orderId = row['order_id']?.toString() ?? '';
      final isRestaurantOrder = _restaurantOrderIds.contains(orderId);
      if (isRestaurantOrder) {
        return row['status_text'] != 'ملغي' &&
            row['provider_confirmation_status'] != 'declined';
      }
      return row['admin_approval_status'] == 'approved';
    }).toList();
    final totalCommission = commissionOrders.fold<double>(0, (sum, row) => sum + value(row, 'commission_amount'));
    final receivedCommission = commissionOrders.fold<double>(0, (sum, row) => sum + value(row, 'dughry_commission_received_amount'));
    final pendingMerchantCommission = commissionOrders.where((row) => row['merchant_paid_at'] == null)
        .fold<double>(0, (sum, row) => sum + value(row, 'commission_amount'));
    final outstandingCommission = commissionOrders.where((row) => row['merchant_paid_at'] != null)
        .fold<double>(0, (sum, row) => sum + (value(row, 'commission_amount') - value(row, 'dughry_commission_received_amount')).clamp(0, double.infinity).toDouble());
    final awaitingMerchant = commissionOrders.where((row) =>
        row['merchant_paid_at'] == null &&
        (row['customer_paid_at'] != null || row['customer_received_at'] != null)).length;
    final awaitingCustomer = commissionOrders.where((row) =>
        row['merchant_paid_at'] != null && row['customer_paid_at'] == null).length;
    final awaitingReceipt = orders.where((row) =>
        row['delivery_status'] == 'delivered' && row['customer_received_at'] == null).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text('آخر تحديث: ${DateTime.now().toLocal().toString().substring(0, 16)}',
          style: const TextStyle(color: DughryColors.inkText, fontSize: 10))),
        TextButton.icon(
          onPressed: _loadingMonitoring ? null : _loadMonitoringData,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('تحديث الآن'),
        ),
      ]),
      if (_loadingMonitoring) const LinearProgressIndicator(),
      if (_monitoringError != null)
        Padding(padding: const EdgeInsets.only(bottom: 8),
          child: Text(_monitoringError!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 11))),
      GridView.count(
        crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 2.35,
        children: [
          _monitoringMetric('طلبات تحت المتابعة', '${orders.length}', Icons.receipt_long_rounded),
          _monitoringMetric('بانتظار تأكيد التاجر', '$awaitingMerchant', Icons.storefront_rounded),
          _monitoringMetric('بانتظار تأكيد العميل', '$awaitingCustomer', Icons.person_outline_rounded),
          _monitoringMetric('بانتظار تأكيد الاستلام', '$awaitingReceipt', Icons.local_shipping_rounded),
          _monitoringMetric('عمولة دوجري المحسوبة', '${totalCommission.toStringAsFixed(2)} ج.م', Icons.calculate_rounded),
          _monitoringMetric('تم تحصيله لدوجري', '${receivedCommission.toStringAsFixed(2)} ج.م', Icons.verified_rounded),
          _monitoringMetric('عمولة بانتظار تأكيد التاجر', '${pendingMerchantCommission.toStringAsFixed(2)} ج.م', Icons.hourglass_top_rounded),
          _monitoringMetric('مستحق لدوجري بعد تأكيد التاجر', '${outstandingCommission.toStringAsFixed(2)} ج.م', Icons.account_balance_wallet_rounded),
        ],
      ),
      const SizedBox(height: 12),
      _adminSectionTitle('تنبيهات ومراجعة الطلبات'),
      if (orders.isEmpty && !_loadingMonitoring)
        const Text('لا توجد طلبات على الخادم أو لم يتم تحميلها.',
          style: TextStyle(color: DughryColors.inkText)),
      ...orders.map((row) {
        final id = row['order_id']?.toString() ?? '—';
        final providerId = row['assigned_provider_id']?.toString() ?? '';
        final providerName = _monitoringProviderNames[providerId] ??
            (providerId.isEmpty ? 'لم يُحدد بعد' : 'مقدم خدمة');
        final expected = value(row, 'commission_amount');
        final received = value(row, 'dughry_commission_received_amount');
        final due = (expected - received).clamp(0, double.infinity).toDouble();
        final merchantPaid = row['merchant_paid_at'] != null;
        final customerPaid = row['customer_paid_at'] != null;
        final receivedOrder = row['customer_received_at'] != null;
        final isRestaurantOrder = _restaurantOrderIds.contains(id);
        final needsMerchant = !merchantPaid && (customerPaid || receivedOrder) &&
            (isRestaurantOrder
                ? row['status_text'] != 'ملغي' && row['provider_confirmation_status'] != 'declined'
                : row['admin_approval_status'] == 'approved');
        return Card(
          color: DughryColors.beigeSurface,
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('طلب $id',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900))),
                Text('${value(row, 'total_amount').toStringAsFixed(2)} ج.م',
                  style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: 5),
              Text('العميل: ${row['customer_full_name'] ?? 'غير مسجل'} • ${row['customer_phone'] ?? ''}\nمقدم الخدمة: $providerName\nالحالة: ${row['delivery_status'] ?? '—'} • الدفع: ${row['payment_status'] ?? '—'}\nتأكيد العميل: ${customerPaid ? 'مؤكد' : 'لم يؤكد'} • تأكيد التاجر: ${merchantPaid ? 'مؤكد' : 'لم يؤكد'} • استلام العميل: ${receivedOrder ? 'مؤكد' : 'لم يؤكد'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 11, height: 1.5)),
              const Divider(color: DughryColors.borderSubtle),
              Text('نسبة دوجري وقت الطلب: ${value(row, 'commission_rate').toStringAsFixed(2)}% • العمولة: ${expected.toStringAsFixed(2)} ج.م • المحصل لدوجري: ${received.toStringAsFixed(2)} ج.م • المتبقي: ${due.toStringAsFixed(2)} ج.م',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 11, height: 1.5)),
              if (needsMerchant)
                const Text('تنبيه: العميل أكد الدفع/الاستلام والتاجر لم يؤكد التحصيل بعد.',
                  style: TextStyle(color: Colors.orangeAccent, fontSize: 11)),
              if (due > 0 && merchantPaid) ...[
                const SizedBox(height: 6),
                Align(alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => _recordCommissionReceipt(row),
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('تسجيل تحصيل عمولة دوجري'),
                  )),
              ],
              if (row['dughry_commission_receipt_note'] != null &&
                  row['dughry_commission_receipt_note'].toString().isNotEmpty)
                Text('ملاحظة التحصيل: ${row['dughry_commission_receipt_note']}',
                  style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
            ]),
          ),
        );
      }),
    ]);
  }

  Widget _monitoringMetric(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.all(9),
    decoration: BoxDecoration(
      color: DughryColors.beigeSurface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: DughryColors.borderSubtle),
    ),
    child: Row(children: [
      Icon(icon, color: DughryColors.goldBright, size: 21),
      const SizedBox(width: 7),
      Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 14)),
          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
        ])),
    ]),
  );

  Future<void> _loadCustomers({bool loadMore = false}) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession) return;
    if (loadMore && (_loadingCustomers || _loadingMoreCustomers || !_hasMoreCustomers)) return;
    final requestId = ++_customerLoadRequestId;
    final nextOffset = loadMore ? _customers.length : 0;
    final searchTerm = _customerSearchTerm.trim();
    if (mounted) {
      setState(() {
        if (loadMore) {
          _loadingMoreCustomers = true;
        } else {
          _loadingCustomers = true;
          _loadingMoreCustomers = false;
          _customersError = null;
        }
      });
    }
    try {
      // Keep PostgREST filter syntax safe while supporting Arabic/English names and phone numbers.
      final safeTerm = searchTerm
          .replaceAll(RegExp(r'[^a-zA-Z0-9\u0600-\u06FF +\-]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      var request = dughryAdminSupabase
          .from('customer_profiles')
          .select('user_id,full_name,phone,country_ar,governorate_ar,center_ar,workplace_text,created_at,updated_at,account_status,profile_image_path');
      if (_customerStatusFilter != 'all') {
        request = request.eq('account_status', _customerStatusFilter);
      }
      if (safeTerm.isNotEmpty) {
        final pattern = safeTerm.replaceAll(' ', '%');
        request = request.or('full_name.ilike.%$pattern%,phone.ilike.%$pattern%');
      }
      final rows = await request
          .order('created_at', ascending: false)
          .range(nextOffset, nextOffset + _customerPageSize);
      final pageRows = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      final hasMore = pageRows.length > _customerPageSize;
      final visibleRows = pageRows.take(_customerPageSize).toList();
      if (!mounted || requestId != _customerLoadRequestId) return;
      setState(() {
        _customers = loadMore ? [..._customers, ...visibleRows] : visibleRows;
        _hasMoreCustomers = hasMore;
        _loadingCustomers = false;
        _loadingMoreCustomers = false;
      });
    } catch (_) {
      if (mounted && requestId == _customerLoadRequestId) setState(() {
        _customersError = 'تعذر تحميل قائمة العملاء. تحقق من الاتصال وصلاحية الإدارة.';
        _loadingCustomers = false;
        _loadingMoreCustomers = false;
      });
    }
  }

  Future<void> _setCustomerStatus(Map<String, dynamic> customer) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession) return;
    final userId = customer['user_id']?.toString();
    if (userId == null || userId.isEmpty) return;
    final suspended = customer['account_status'] == 'suspended';
    final nextStatus = suspended ? 'active' : 'suspended';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: Text(suspended ? 'إعادة تفعيل العميل؟' : 'إيقاف العميل مؤقتًا؟',
          style: const TextStyle(color: DughryColors.inkText)),
        content: Text(
          suspended
              ? 'سيتمكن العميل من استخدام حسابه مرة أخرى، مع الاحتفاظ ببياناته وطلباته.'
              : 'سيُمنع العميل من استخدام حسابه مؤقتًا، دون حذف الحساب أو الطلبات أو السجل.',
          style: const TextStyle(color: DughryColors.inkText)),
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
        if (index >= 0) {
          _customers[index] = {..._customers[index], 'account_status': nextStatus};
        }
      });
      // Reload from the server so an active/suspended filter is immediately respected.
      await _loadCustomers();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(suspended ? 'تمت إعادة تفعيل حساب العميل.' : 'تم إيقاف حساب العميل مؤقتًا.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تعذر تحديث حالة العميل: $error'),
      ));
    }
  }


  Future<void> _showCustomerDetails(Map<String, dynamic> customer) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession) return;
    final userId = customer['user_id']?.toString();
    if (userId == null || userId.isEmpty) return;

    List<Map<String, dynamic>> addresses = [];
    List<Map<String, dynamic>> orders = [];
    String? addressError;
    String? ordersError;
    String? photoUrl;
    try {
      final imagePath = customer['profile_image_path'] as String?;
      if (imagePath != null && imagePath.isNotEmpty) {
        photoUrl = await dughryAdminSupabase.storage
            .from('customer-profiles')
            .createSignedUrl(imagePath, 3600);
      }
    } catch (_) {
      photoUrl = null;
    }
    try {
      final rows = await dughryAdminSupabase
          .from('customer_addresses')
          .select('id,label,governorate_ar,center_ar,address_text,latitude,longitude,is_default,created_at')
          .eq('user_id', userId)
          .order('is_default', ascending: false)
          .order('created_at', ascending: false);
      addresses = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
    } catch (_) {
      addressError = 'العناوين غير متاحة لهذه الجلسة الإدارية أو تعذر تحميلها.';
    }
    try {
      final rows = await dughryAdminSupabase
          .from('customer_orders')
          .select('order_id,created_at,summary_text,total_amount,admin_approval_status,delivery_status,payment_status')
          .eq('customer_user_id', userId)
          .order('created_at', ascending: false)
          .limit(30);
      orders = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
    } catch (_) {
      ordersError = 'تعذر تحميل سجل الطلبات لهذا العميل.';
    }
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: DughryColors.beigeSurface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.of(dialogContext).size.height * 0.88,
          ),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                decoration: const BoxDecoration(
                  color: DughryColors.royalNavyDeep,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 27,
                      backgroundColor: DughryColors.beigeRaised,
                      backgroundImage: photoUrl == null ? null : NetworkImage(photoUrl),
                      child: photoUrl == null
                          ? const Icon(Icons.person_outline, color: DughryColors.inkText, size: 28)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        customer['full_name']?.toString().trim().isNotEmpty == true
                            ? customer['full_name'].toString()
                            : 'ملف العميل',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white, fontSize: 18,
                          fontWeight: FontWeight.w900, height: 1.3,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _customerDetailSection('البيانات الأساسية', [
                      _customerDetailLine('رقم الهاتف', customer['phone']),
                      _customerDetailLine('الدولة', customer['country_ar']),
                      _customerDetailLine('المحافظة', customer['governorate_ar']),
                      _customerDetailLine('المركز / المدينة', customer['center_ar']),
                      _customerDetailLine('مكان العمل', customer['workplace_text']),
                      _customerDetailLine(
                        'حالة الحساب',
                        customer['account_status'] == 'suspended' ? 'موقوف مؤقتًا' : 'نشط',
                      ),
                      _customerDetailLine('تاريخ التسجيل', customer['created_at']),
                      _customerDetailLine('آخر تحديث', customer['updated_at']),
                    ]),
                    const SizedBox(height: 12),
                    _customerDetailSection('العناوين المحفوظة', [
                      if (addressError != null)
                        Text(addressError, style: const TextStyle(
                          color: DughryColors.inkText, fontSize: 13, height: 1.5)),
                      if (addressError == null && addresses.isEmpty)
                        const Text('لا توجد عناوين محفوظة لهذا العميل.',
                          style: TextStyle(color: DughryColors.inkText, fontSize: 13)),
                      ...addresses.map((address) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(child: Text(
                                address['label']?.toString().isNotEmpty == true
                                    ? address['label'].toString() : 'عنوان محفوظ',
                                style: const TextStyle(
                                  color: DughryColors.royalNavyDeep,
                                  fontWeight: FontWeight.w900, fontSize: 14),
                              )),
                              if (address['is_default'] == true)
                                const Chip(
                                  label: Text('العنوان الافتراضي'),
                                  visualDensity: VisualDensity.compact,
                                ),
                            ]),
                            Text(
                              '${address['address_text'] ?? ''}\n${address['governorate_ar'] ?? ''} • ${address['center_ar'] ?? ''}',
                              style: const TextStyle(
                                color: DughryColors.inkText, fontSize: 13, height: 1.5),
                            ),
                            if (address['latitude'] != null && address['longitude'] != null)
                              Text(
                                'الإحداثيات: ${address['latitude']}, ${address['longitude']}',
                                style: const TextStyle(
                                  color: DughryColors.inkText, fontSize: 11),
                              ),
                          ],
                        ),
                      )),
                    ]),
                    const SizedBox(height: 12),
                    _customerDetailSection('سجل الطلبات (عرض فقط)', [
                      if (ordersError != null)
                        Text(ordersError, style: const TextStyle(
                          color: DughryColors.inkText, fontSize: 13, height: 1.5)),
                      if (ordersError == null && orders.isEmpty)
                        const Text('لا توجد طلبات مرتبطة بهذا الحساب.',
                          style: TextStyle(color: DughryColors.inkText, fontSize: 13)),
                      ...orders.map((order) => Container(
                        margin: const EdgeInsets.only(bottom: 9),
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: DughryColors.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('طلب ${order['order_id'] ?? ''}',
                              style: const TextStyle(
                                color: DughryColors.royalNavyDeep,
                                fontWeight: FontWeight.w900, fontSize: 13)),
                            const SizedBox(height: 4),
                            Text(
                              '${order['summary_text'] ?? 'طلب عميل'}\nالقيمة: ${order['total_amount'] ?? '—'} ج.م\nالحالة: ${order['admin_approval_status'] ?? '—'} • التسليم: ${order['delivery_status'] ?? '—'} • الدفع: ${order['payment_status'] ?? '—'}\nالتاريخ: ${order['created_at'] ?? '—'}',
                              style: const TextStyle(
                                color: DughryColors.inkText, fontSize: 12, height: 1.5),
                            ),
                          ],
                        ),
                      )),
                    ]),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('إغلاق الملف'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _customerDetailSection(String title, List<Widget> children) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: DughryColors.borderSubtle),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(
          color: DughryColors.royalNavyDeep,
          fontSize: 15, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );

  Widget _customerDetailLine(String label, dynamic value) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(label, style: const TextStyle(
            color: DughryColors.inkText, fontSize: 12, fontWeight: FontWeight.w800)),
        ),
        Expanded(child: Text(
          value == null || value.toString().trim().isEmpty ? 'غير مسجل' : value.toString(),
          style: const TextStyle(
            color: DughryColors.inkText, fontSize: 13, height: 1.4),
        )),
      ],
    ),
  );

  @override
  void dispose() {
    DughryNotificationStore.items.removeListener(_handleAdminNotificationsChanged);
    _areaSearchController.dispose();
    _customerSearchController.dispose();
    _providerSearchController.dispose();
    super.dispose();
  }

  Future<void> _showCategoryEditor([DughryCategoryItem? category]) async {
    final titleController = TextEditingController(text: category?.titleAr ?? '');
    final groupController = TextEditingController(text: category?.groupType ?? 'عام');
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: Text(category == null ? 'إضافة قسم جديد' : 'تعديل القسم',
          style: const TextStyle(color: DughryColors.inkText)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleController, autofocus: true,
              style: const TextStyle(color: DughryColors.inkText),
              decoration: const InputDecoration(labelText: 'اسم القسم')),
            TextField(controller: groupController,
              style: const TextStyle(color: DughryColors.inkText),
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
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('حذف القسم؟', style: TextStyle(color: DughryColors.inkText)),
        content: Text('سيتم حذف قسم "${category.titleAr}" من قائمة الأقسام.',
          style: const TextStyle(color: DughryColors.inkText)),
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
  Widget _transportDocumentPreview(String title, String? path, {bool privateDocument = true}) {
    if (path == null || path.isEmpty) return const SizedBox.shrink();
    final Future<String> urlFuture = privateDocument
        ? dughryAdminSupabase.storage.from('provider-documents').createSignedUrl(path, 180)
        : Future<String>.value(dughrySupabase.storage.from('provider-profiles').getPublicUrl(path));
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _applicantInfo(title, 'مرفق'),
        FutureBuilder<String>(
          future: urlFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return const Text('تعذر فتح المستند', style: TextStyle(color: DughryColors.inkText));
            }
            return ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(snapshot.data!, height: 150, width: double.infinity, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Text('تعذر عرض الملف المرفق', style: TextStyle(color: DughryColors.inkText)),
              ),
            );
          },
        ),
      ]),
    );
  }

  Future<void> _showProviderDetails(RegistrationRequestRecord record) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession ||
        dughryAdminSupabase.auth.currentUser == null ||
        !record.role.isProvider) {
      return;
    }

    List<Map<String, dynamic>> catalogItems = [];
    String? catalogError;
    var loadingCatalog = true;
    try {
      final rows = await dughryAdminSupabase
          .from('provider_catalog_items')
          .select('id,name,price,unit_label,status,description,image_url,created_at')
          .eq('provider_id', record.id)
          .order('created_at', ascending: false);
      catalogItems = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
      loadingCatalog = false;
    } catch (error) {
      loadingCatalog = false;
      catalogError = 'تعذر قراءة كتالوج مقدم الخدمة بصلاحيات الإدارة: $error';
    }
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: DughryColors.beigeSurface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.of(dialogContext).size.height * .82,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(record.fullName,
                  style: const TextStyle(
                    color: DughryColors.royalNavyDeep,
                    fontSize: 18,
                    fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                _applicantInfo('نوع الحساب', record.role.labelAr),
                _applicantInfo('رقم الهاتف', record.phone),
                _applicantInfo('المحافظة', record.governorateAr),
                _applicantInfo('المركز / العنوان', record.addressOrCenter),
                _applicantInfo('النشاط / التخصص المسجل', record.primaryDetail),
                _applicantInfo('تفاصيل إضافية مسجلة', record.secondaryDetail),
                _applicantInfo('حالة الحساب', record.status.toString().split('.').last),
                _applicantInfo('تاريخ التسجيل', record.createdAt.toString()),
                _applicantInfo('العقد', record.acceptedContract ? 'موافق عليه' : 'غير مكتمل'),
                _applicantInfo('إصدار العقد', record.contractVersion ?? 'غير محدد'),
                _applicantInfo('تاريخ الموافقة', record.acceptedAt?.toString() ?? 'غير مسجل'),
                _applicantInfo('نص الاتفاقية حسب الإصدار المسجل', DughryProviderContract.textForVersion(record.contractVersion) ?? 'لا توجد نسخة معروفة لهذا الإصدار في سجل الاتفاقيات الحالي.'),
                const Divider(color: DughryColors.borderSubtle, height: 24),
                const Text('الخدمات / المنتجات والأسعار المسجلة',
                  style: TextStyle(
                    color: DughryColors.royalNavyDeep,
                    fontSize: 14,
                    fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (loadingCatalog)
                  const Center(child: Padding(
                    padding: EdgeInsets.all(14),
                    child: CircularProgressIndicator())),
                if (catalogError != null)
                  Text(catalogError!,
                    style: const TextStyle(color: DughryColors.crimsonRed, fontSize: 12)),
                if (!loadingCatalog && catalogError == null && catalogItems.isEmpty)
                  const Text('لم يحدد مقدم الخدمة خدمات أو أسعارًا بعد.',
                    style: TextStyle(color: DughryColors.inkText, fontSize: 12)),
                ...catalogItems.map((item) {
                  final price = item['price'];
                  final priceText = price == null ? 'السعر غير محدد' : '${price} ج.م';
                  final unit = item['unit_label']?.toString().trim() ?? '';
                  final description = item['description']?.toString().trim() ?? '';
                  final status = item['status']?.toString() ?? 'غير محدد';
                  return Card(
                    color: Colors.white,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item['name']?.toString() ?? 'خدمة بدون اسم',
                            style: const TextStyle(
                              color: DughryColors.royalNavyDeep,
                              fontWeight: FontWeight.w900)),
                          const SizedBox(height: 4),
                          Text('$priceText${unit.isEmpty ? '' : ' • $unit'}',
                            style: const TextStyle(
                              color: DughryColors.inkText,
                              fontWeight: FontWeight.w800)),
                          Text('الحالة: $status',
                            style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                          if (description.isNotEmpty)
                            Text(description,
                              style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('إغلاق الملف')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _reviewApplicant(RegistrationRequestRecord record) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مراجعة طلبات الانضمام تحتاج جلسة مدير حقيقية متصلة بالخادم.')),
      );
      return;
    }

    try {
      await DughryPortalStore.refreshRemoteRequests();
      final initialRow = await dughryAdminSupabase
          .from('registration_requests')
          .select('id,role,provider_type,status,accepted_contract,contract_version,accepted_at')
          .eq('id', record.id)
          .maybeSingle();
      if (initialRow == null || initialRow['status'] != 'pendingAdmin') {
        await _loadRemoteRequests();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('طلب الانضمام لم يعد معلقًا. تم تحديث القائمة.')),
        );
        return;
      }

      final roleName = (initialRow['provider_type'] as String?)?.trim().isNotEmpty == true
          ? initialRow['provider_type'] as String
          : initialRow['role'] as String? ?? '';
      final role = UserRoleType.values.firstWhere(
        (value) => value.name == roleName,
        orElse: () => UserRoleType.customer,
      );
      if (!role.isProvider) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('هذا الطلب خارج إدارة مقدمي الخدمات العامة.')),
        );
        return;
      }

      final freshRecords = DughryPortalStore.records
          .where((item) => item.id == record.id)
          .toList();
      if (freshRecords.isEmpty ||
          freshRecords.first.status != RegistrationStatus.pendingAdmin ||
          freshRecords.first.role != role) {
        await _loadRemoteRequests();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('بيانات الطلب تغيرت. تم تحديث القائمة قبل المراجعة.')),
        );
        return;
      }
      final applicant = freshRecords.first;
      final contractVersion = initialRow['contract_version']?.toString().trim() ?? '';
      final acceptedAt = initialRow['accepted_at'];
      final canApprove = initialRow['accepted_contract'] == true &&
          contractVersion.isNotEmpty && acceptedAt != null;
      final acceptedContractText =
          DughryProviderContract.textForVersion(contractVersion);
      final imagePath = applicant.profileImagePath;
      final hasLocalImage = imagePath != null && File(imagePath).existsSync();
      final hasImage = imagePath != null && imagePath.isNotEmpty;
      final transport = applicant.transportDetails;
      final documents = Map<String, dynamic>.from(transport['documents'] as Map? ?? const {});
      final vehiclePhotos = List<String>.from(transport['vehicle_photo_paths'] as List? ?? const []);
      final decision = await showDialog<RegistrationStatus>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: Text(applicant.fullName, style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasImage)
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: hasLocalImage
                          ? Image.file(File(imagePath!), width: 112, height: 112, fit: BoxFit.cover)
                          : Image.network(
                              dughrySupabase.storage.from('provider-profiles').getPublicUrl(imagePath!),
                              width: 112, height: 112, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(Icons.person, color: DughryColors.inkText, size: 42),
                            ),
                    ),
                  ),
                if (hasImage) const SizedBox(height: 12),
                _applicantInfo('نوع الحساب', applicant.role.labelAr),
                _applicantInfo('رقم الهاتف', applicant.phone),
                _applicantInfo('المحافظة', applicant.governorateAr),
                _applicantInfo('المركز / العنوان', applicant.addressOrCenter),
                _applicantInfo('النشاط / التخصص', applicant.primaryDetail),
                _applicantInfo('التفاصيل الإضافية', applicant.secondaryDetail),
                if (applicant.role == UserRoleType.transportProvider) ...[
                  const Divider(color: DughryColors.borderSubtle),
                  _applicantInfo('نوع المركبة', transport['vehicle_type'] as String? ?? ''),
                  _applicantInfo('الشركة والموديل', '${transport['make'] ?? ''} ${transport['model'] ?? ''}'),
                  _applicantInfo('سنة الصنع واللون', '${transport['year'] ?? ''} - ${transport['color'] ?? ''}'),
                  _applicantInfo('رقم اللوحة (للإدارة فقط)', transport['plate_number'] as String? ?? ''),
                  _applicantInfo('عدد الركاب', transport['passenger_capacity'] as String? ?? ''),
                  _applicantInfo('الحمولة', transport['cargo_capacity'] as String? ?? ''),
                  _applicantInfo('الخدمات', (transport['services'] as List? ?? const []).join('، ')),
                  _applicantInfo('السعر المبدئي', transport['starting_price'] as String? ?? ''),
                  _applicantInfo('مناطق العمل', transport['service_areas'] as String? ?? ''),
                  _applicantInfo('مواعيد التوافر', transport['availability'] as String? ?? ''),
                  const SizedBox(height: 8),
                  const Text('صور المركبة', style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w800)),
                  ...vehiclePhotos.map((path) => _transportDocumentPreview('صورة المركبة', path, privateDocument: false)),
                  const SizedBox(height: 8),
                  const Text('مستندات الرخص - للإدارة وصاحب الحساب فقط', style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w800)),
                  _transportDocumentPreview('رخصة القيادة - الوجه الأمامي', documents['driver_license_front'] as String?),
                  _transportDocumentPreview('رخصة القيادة - الوجه الخلفي', documents['driver_license_back'] as String?),
                  _transportDocumentPreview('رخصة المركبة - الوجه الأمامي', documents['vehicle_license_front'] as String?),
                  _transportDocumentPreview('رخصة المركبة - الوجه الخلفي', documents['vehicle_license_back'] as String?),
                  _applicantInfo('انتهاء رخصة القيادة', documents['driver_license_expiry'] as String? ?? ''),
                  _applicantInfo('انتهاء رخصة المركبة', documents['vehicle_license_expiry'] as String? ?? ''),
                ],
                _applicantInfo('تاريخ التقديم', applicant.createdAt.toString()),
                _applicantInfo('العقد', applicant.acceptedContract ? 'موافق عليه' : 'لم تتم الموافقة'),
                _applicantInfo('إصدار العقد', applicant.contractVersion ?? 'غير محدد'),
                _applicantInfo('فترة السماح', '${applicant.gracePeriodDays} يوم'),
                _applicantInfo('تاريخ الموافقة', applicant.acceptedAt?.toString() ?? 'غير مسجل'),
                _applicantInfo('نص الاتفاقية حسب الإصدار المسجل', acceptedContractText ?? 'لا توجد نسخة معروفة لهذا الإصدار في سجل الاتفاقيات الحالي.'),
                if (!hasImage && imagePath != null)
                  const Text('تعذر عرض الصورة المرفوعة من هذا الجهاز.', style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق')),
            if (DughryPortalStore.isAdminAuthenticated &&
                !DughryPortalStore.isAdminPreviewSession) ...[
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, RegistrationStatus.rejected),
                child: const Text('رفض', style: TextStyle(color: Colors.redAccent)),
              ),
              FilledButton(
                onPressed: canApprove
                    ? () => Navigator.pop(dialogContext, RegistrationStatus.active)
                    : null,
                child: const Text('اعتماد'),
              ),
              if (!canApprove)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'لا يمكن الاعتماد قبل تسجيل موافقة العقد وإصداره وتاريخ الموافقة.',
                    style: TextStyle(color: DughryColors.inkText, fontSize: 11),
                  ),
                ),
            ] else
              const Padding(
                padding: EdgeInsets.only(left: 8, right: 8, bottom: 8),
                child: Text(
                  'المعاينة للعرض فقط؛ يلزم تسجيل دخول إداري موثّق لاتخاذ قرار.',
                  style: TextStyle(color: DughryColors.inkText, fontSize: 11),
                ),
              ),
          ],
        ),
      );
      if (decision == null || !mounted) return;

      // Revalidate identity, provider scope, contract metadata, and pending status
      // immediately before the compare-and-set write.
      if (!DughryPortalStore.isAdminAuthenticated ||
          DughryPortalStore.isAdminPreviewSession) {
        throw StateError('انتهت جلسة المدير. سجل الدخول مرة أخرى قبل حفظ القرار.');
      }
      final currentRow = await dughryAdminSupabase
          .from('registration_requests')
          .select('id,role,provider_type,status,accepted_contract,contract_version,accepted_at')
          .eq('id', applicant.id)
          .maybeSingle();
      if (currentRow == null || currentRow['status'] != 'pendingAdmin') {
        await _loadRemoteRequests();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت مراجعة الطلب أو تغييره بالفعل. تم تحديث القائمة دون تكرار القرار.')),
        );
        return;
      }
      final currentRoleName = (currentRow['provider_type'] as String?)?.trim().isNotEmpty == true
          ? currentRow['provider_type'] as String
          : currentRow['role'] as String? ?? '';
      final currentRole = UserRoleType.values.firstWhere(
        (value) => value.name == currentRoleName,
        orElse: () => UserRoleType.customer,
      );
      if (!currentRole.isProvider ||
          currentRow['role'] != initialRow['role'] ||
          currentRow['provider_type'] != initialRow['provider_type']) {
        throw StateError('تغير نوع الحساب أو أصبح خارج نطاق هذه الإدارة.');
      }
      if (decision == RegistrationStatus.active &&
          (currentRow['accepted_contract'] != true ||
           (currentRow['contract_version']?.toString().trim().isNotEmpty ?? false) == false ||
           currentRow['accepted_at'] == null ||
           currentRow['contract_version'] != initialRow['contract_version'] ||
           currentRow['accepted_at'] != initialRow['accepted_at'])) {
        throw StateError('بيانات موافقة العقد تغيرت. أعد فتح الطلب وتحقق منها.');
      }

      var updateQuery = dughryAdminSupabase
          .from('registration_requests')
          .update({'status': decision.name})
          .eq('id', applicant.id)
          .eq('status', 'pendingAdmin')
          .eq('role', currentRow['role']);
      if (currentRow['provider_type'] == null) {
        updateQuery = updateQuery.isFilter('provider_type', null);
      } else {
        updateQuery = updateQuery.eq('provider_type', currentRow['provider_type']);
      }
      if (decision == RegistrationStatus.active) {
        updateQuery = updateQuery
            .eq('accepted_contract', true)
            .eq('contract_version', currentRow['contract_version'])
            .eq('accepted_at', currentRow['accepted_at']);
      }
      final changed = await updateQuery.select('id');
      if ((changed as List).isEmpty) {
        await _loadRemoteRequests();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الطلب اتغير أثناء المراجعة. تم تحديث القائمة دون تكرار القرار.')),
        );
        return;
      }
      await DughryPortalStore.refreshRemoteRequests();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(decision == RegistrationStatus.active
              ? 'تم اعتماد مقدم الخدمة وتحديث القائمة من الخادم.'
              : 'تم رفض طلب الانضمام وتحديث القائمة من الخادم.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ قرار المراجعة: $error')),
        );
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
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('إعلانات السوق المعلقة',
            style: TextStyle(color: DughryColors.inkText)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: pending.length,
            separatorBuilder: (_, __) => const Divider(color: DughryColors.beigeRaised),
            itemBuilder: (context, index) {
              final item = pending[index];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.title,
                    style: const TextStyle(color: DughryColors.inkText)),
                subtitle: Text(
                  '${item.sellerName} • ${item.governorateAr} • ${item.price.toStringAsFixed(0)} ج.م',
                  style: const TextStyle(color: DughryColors.inkText),
                ),
                trailing: const Icon(Icons.chevron_left,
                    color: DughryColors.inkText),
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
    String? proofUrl;
    try {
      proofUrl = await DughryMarketplaceStore.paymentProofSignedUrl(item.paymentProofPath);
    } catch (_) {
      proofUrl = null;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: Text(item.title,
            style: const TextStyle(color: DughryColors.inkText)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _applicantInfo('الوصف', item.description),
              _applicantInfo('صاحب الإعلان', item.sellerName),
              _applicantInfo('المحافظة', item.governorateAr),
              _applicantInfo('السعر', '${item.price.toStringAsFixed(0)} ج.م'),
              _applicantInfo('رسوم الإعلان', '${item.paymentFeeAmount.toStringAsFixed(0)} ج.م'),
              _applicantInfo('حالة التحويل', item.paymentStatus == 'verified' ? 'تم التحقق' : item.paymentStatus == 'rejected' ? 'مرفوض' : 'بانتظار التحقق'),
              if (proofUrl != null) ...[
                const SizedBox(height: 8),
                const Text('إثبات التحويل (خاص بالإدارة)', style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(proofUrl, height: 220, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Text('تعذر عرض صورة الإثبات.'))),
              ] else
                const Text('لم نتمكن من تحميل إثبات التحويل. لا تعتمد الإعلان قبل التحقق منه.', style: TextStyle(color: DughryColors.crimsonRed, fontSize: 11)),
              const Text(
                'رقم هاتف البائع غير متاح في شاشة المراجعة الحالية.',
                style: TextStyle(color: DughryColors.inkText, fontSize: 11),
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
            onPressed: proofUrl == null ? null : () async {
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

  Future<void> _showMarketplaceAdminOverview() async {
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('إدارة السوق المفتوح تحتاج جلسة مدير موثقة متصلة بالخادم.'),
      ));
      return;
    }
    try {
      await DughryMarketplaceStore.refreshRemoteAdminListings();
      final requests = await dughryAdminSupabase
          .from('marketplace_purchase_requests')
          .select('id,listing_id,buyer_user_id,seller_user_id,status,created_at')
          .order('created_at', ascending: false).limit(40);
      final messages = await dughryAdminSupabase
          .from('marketplace_messages')
          .select('id,request_id,sender_user_id,body,created_at')
          .order('created_at', ascending: false).limit(30);
      final reports = await dughryAdminSupabase
          .from('marketplace_reports')
          .select('id,listing_id,reporter_user_id,reason,status,created_at')
          .order('created_at', ascending: false).limit(40);
      final feeLedgerRows = await dughryAdminSupabase
          .from('marketplace_fee_ledger')
          .select('listing_id,seller_name,amount,verified_at')
          .order('verified_at', ascending: false);
      final feeLedger = (feeLedgerRows as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      final verifiedFees = feeLedger.fold<double>(0,
          (sum, row) => sum + ((row['amount'] as num?)?.toDouble() ?? 0));
      final pendingFees = DughryMarketplaceStore.listings
          .where((item) => item.paymentStatus == 'pending')
          .fold<double>(0, (sum, item) => sum + item.paymentFeeAmount);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: const Text('إدارة سوق دوجري المفتوح',
              style: TextStyle(color: DughryColors.inkText)),
          content: SizedBox(
            width: double.maxFinite,
            height: 520,
            child: ListView(children: [
              Text('الإعلانات: ${DughryMarketplaceStore.listings.length} • رسوم تم التحقق منها: ${verifiedFees.toStringAsFixed(0)} ج.م • رسوم بانتظار المراجعة: ${pendingFees.toStringAsFixed(0)} ج.م',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
              const Divider(),
              Text('دفتر رسوم السوق المفتوح — إجمالي المقبوض: ${verifiedFees.toStringAsFixed(0)} ج.م',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              if (feeLedger.isEmpty)
                const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد رسوم معتمدة مسجلة بعد.', style: TextStyle(color: DughryColors.inkText))),
              ...feeLedger.map((entry) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${entry['seller_name'] ?? 'صاحب إعلان'} • ${((entry['amount'] as num?)?.toDouble() ?? 0).toStringAsFixed(0)} ج.م',
                    style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                subtitle: Text('الإعلان: ${entry['listing_id']} • ${entry['verified_at'] ?? ''}',
                    style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
              )),
              const Divider(),
              const Text('الإعلانات وحالاتها', style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              ...DughryMarketplaceStore.listings.map((item) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.title, style: const TextStyle(color: DughryColors.inkText)),
                subtitle: Text('${item.status.labelAr} • التحويل: ${item.paymentStatus == 'verified' ? 'تم التحقق' : item.paymentStatus == 'rejected' ? 'مرفوض' : 'معلق'}',
                    style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                trailing: item.status == MarketListingStatus.approved
                    ? TextButton(onPressed: () async {
                        await DughryMarketplaceStore.setStatus(item.id, MarketListingStatus.suspended);
                      }, child: const Text('إخفاء'))
                    : item.status == MarketListingStatus.suspended && item.paymentStatus == 'verified'
                        ? TextButton(onPressed: () async {
                            await DughryMarketplaceStore.setStatus(item.id, MarketListingStatus.approved);
                          }, child: const Text('إعادة عرض'))
                        : null,
              )),
              const Divider(),
              Text('طلبات الشراء (${(requests as List).length})',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              ...(requests as List).map((row) {
                final request = Map<String, dynamic>.from(row as Map);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('إعلان: ${request['listing_id']}', style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                  subtitle: Text('الحالة: ${request['status']} • رقم الطلب: ${request['id']}', style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
                );
              }),
              const Divider(),
              Text('آخر الرسائل (${(messages as List).length})',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              ...(messages as List).map((row) {
                final message = Map<String, dynamic>.from(row as Map);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(message['body']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                  subtitle: Text('طلب: ${message['request_id']} • مرسل: ${message['sender_user_id']}',
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
                );
              }),
              const Divider(),
              Text('البلاغات (${(reports as List).length})',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              ...(reports as List).map((row) {
                final report = Map<String, dynamic>.from(row as Map);
                final resolved = report['status'] == 'resolved';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(report['reason']?.toString() ?? '', style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                  subtitle: Text('الإعلان: ${report['listing_id']} • الحالة: ${report['status']}',
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
                  trailing: resolved ? const Icon(Icons.check_circle, color: DughryColors.goldBright)
                      : TextButton(onPressed: () async {
                          await dughryAdminSupabase.from('marketplace_reports')
                              .update({'status': 'resolved', 'reviewed_at': DateTime.now().toUtc().toIso8601String()})
                              .eq('id', report['id']);
                        }, child: const Text('تمت المراجعة')),
                );
              }),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إغلاق'))],
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحميل إدارة السوق المفتوح: $error')),
      );
    }
  }

  Future<void> _reviewProviderProfileChange(Map<String, dynamic> request) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مراجعة طلبات التعديل تحتاج جلسة مدير حقيقية متصلة بالخادم.')),
      );
      return;
    }

    final requestId = request['id']?.toString() ?? '';
    final providerRequestId = request['provider_request_id']?.toString() ?? '';
    if (requestId.isEmpty || providerRequestId.isEmpty) return;

    try {
      // Refresh the provider record and re-read the request: a card may be stale.
      await DughryPortalStore.refreshRemoteRequests();
      final freshRequest = await dughryAdminSupabase
          .from('provider_profile_change_requests')
          .select('id,provider_request_id,provider_user_id,requested_changes,status,submitted_at')
          .eq('id', requestId)
          .maybeSingle();
      if (freshRequest == null || freshRequest['status'] != 'pending' ||
          freshRequest['provider_request_id']?.toString() != providerRequestId) {
        await _loadRemoteRequests();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت مراجعة هذا الطلب بالفعل أو لم يعد متاحًا. تم تحديث القائمة.')),
        );
        return;
      }

      final providerRows = DughryPortalStore.records
          .where((record) => record.id == providerRequestId)
          .toList();
      if (providerRows.isEmpty ||
          !providerRows.first.role.isProvider) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('طلب التعديل ده خارج إدارة مقدمي الخدمات العامة.')),
        );
        return;
      }
      final providerRow = await dughryAdminSupabase
          .from('registration_requests')
          .select('id,role,provider_type,status,full_name,phone,email,governorate_ar,address_or_center,primary_detail,secondary_detail,profile_image_path,business_image_path')
          .eq('id', providerRequestId)
          .maybeSingle();
      if (providerRow == null ||
          !providerRows.first.role.isProvider) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر التحقق من مقدم الخدمة أو أنه خارج نطاق هذه الإدارة.')),
        );
        return;
      }

      final changes = Map<String, dynamic>.from(
          freshRequest['requested_changes'] as Map? ?? const {});
      final rejectionController = TextEditingController();
      String displayValue(dynamic value) {
        final text = value?.toString().trim() ?? '';
        return text.isEmpty ? 'غير محدد' : text;
      }
      Widget compareField(String label, String key, {bool image = false}) {
        if (!changes.containsKey(key)) return const SizedBox.shrink();
        final current = image
            ? ((providerRow[key] as String?)?.isNotEmpty ?? false
                ? 'توجد صورة محفوظة حاليًا' : 'لا توجد صورة محفوظة')
            : displayValue(providerRow[key]);
        final requested = image
            ? ((changes[key] as String?)?.isNotEmpty ?? false
                ? 'تم إرفاق صورة جديدة' : 'إزالة / عدم إرفاق صورة')
            : displayValue(changes[key]);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: DughryColors.goldBright.withValues(alpha: 0.35)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(
                color: DughryColors.inkText, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text('الحالي: $current',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
              Text('المطلوب: $requested',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
            ]),
          ),
        );
      }

      final decision = await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            backgroundColor: DughryColors.beigeSurface,
            title: const Text('مراجعة تعديل بيانات مقدم الخدمة',
              style: TextStyle(color: DughryColors.inkText)),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min, children: [
                  Text('مقدم الخدمة: ${providerRows.first.fullName}',
                    style: const TextStyle(color: DughryColors.inkText,
                      fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  compareField('الاسم الشخصي', 'full_name'),
                  compareField('رقم الهاتف', 'phone'),
                  compareField('البريد الإلكتروني (للعرض فقط)', 'email'),
                  compareField('المحافظة', 'governorate_ar'),
                  compareField('العنوان / المركز', 'address_or_center'),
                  compareField('التصنيف / التخصص', 'primary_detail'),
                  compareField('تفاصيل النشاط', 'secondary_detail'),
                  compareField('الصورة الشخصية', 'profile_image_path', image: true),
                  compareField('صورة / شعار النشاط', 'business_image_path', image: true),
                  if ((changes['profile_image_path'] as String?)?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 4),
                    ClipRRect(borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        dughrySupabase.storage.from('provider-profiles')
                            .getPublicUrl(changes['profile_image_path'] as String),
                        height: 110, width: double.infinity, fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Text(
                          'تعذر تحميل الصورة الشخصية الجديدة',
                          style: TextStyle(color: DughryColors.inkText)),
                      )),
                  ],
                  if ((changes['business_image_path'] as String?)?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 8),
                    ClipRRect(borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        dughrySupabase.storage.from('provider-profiles')
                            .getPublicUrl(changes['business_image_path'] as String),
                        height: 110, width: double.infinity, fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Text(
                          'تعذر تحميل شعار النشاط الجديد',
                          style: TextStyle(color: DughryColors.inkText)),
                      )),
                  ],
                  const SizedBox(height: 10),
                  const Text(
                    'الاعتماد متوقف مؤقتًا حتى تجهيز حفظ ذري يحدّث بيانات مقدم الخدمة وقرار الطلب معًا دون احتمال حفظ جزئي.',
                    style: TextStyle(color: DughryColors.inkText, fontSize: 12)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: rejectionController,
                    minLines: 2,
                    maxLines: 4,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'سبب الرفض (مطلوب عند الرفض)',
                      hintText: 'اكتب سببًا واضحًا لمقدم الخدمة',
                      filled: true, fillColor: Colors.white,
                    ),
                  ),
                ]),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'cancel'),
                child: const Text('إغلاق')),
              TextButton(
                onPressed: rejectionController.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(dialogContext, 'reject'),
                child: const Text('رفض التعديل')),
              FilledButton(
                onPressed: null,
                child: const Text('الاعتماد بعد تأمين الحفظ')),
            ],
          ),
        ),
      );
      final rejectionReason = rejectionController.text.trim();
      rejectionController.dispose();
      if (decision != 'reject' || !mounted) return;
      if (rejectionReason.isEmpty) return;

      // Re-check the live admin identity at the write boundary after the dialog.
      if (!DughryPortalStore.isAdminAuthenticated ||
          DughryPortalStore.isAdminPreviewSession) {
        throw StateError('انتهت جلسة المدير. سجل الدخول مرة أخرى قبل حفظ القرار.');
      }
      // Rejection changes one row only; the pending predicate prevents stale/double review.
      final updated = await dughryAdminSupabase
          .from('provider_profile_change_requests')
          .update({
            'status': 'rejected',
            'rejection_reason': rejectionReason,
            'reviewed_at': DateTime.now().toUtc().toIso8601String(),
            'reviewed_by': dughryAdminSupabase.auth.currentUser?.id,
          })
          .eq('id', requestId)
          .eq('provider_request_id', providerRequestId)
          .eq('status', 'pending')
          .select('id');
      if ((updated as List).isEmpty) {
        await _loadRemoteRequests();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الطلب اتراجع أو اتغير بالفعل. تم تحديث القائمة دون تكرار القرار.')),
        );
        return;
      }
      await _loadRemoteRequests();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم رفض طلب التعديل وحفظ سبب الرفض.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ قرار المراجعة: $error')),
      );
    }
  }

  Future<void> _showPendingApplicantsDialog() async {
    final pending = DughryPortalStore.records
        .where((record) =>
            record.status == RegistrationStatus.pendingAdmin &&
            record.role.isProvider)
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
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('طلبات الانضمام المعلقة',
            style: TextStyle(color: DughryColors.inkText)),
        content: SizedBox(
          width: double.maxFinite,
          height: 320,
          child: ListView(
            children: pending.map((record) => ListTile(
              title: Text(record.fullName,
                  style: const TextStyle(color: DughryColors.inkText)),
              subtitle: Text(
                '${record.role.labelAr} • ${record.phone}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 11),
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
        SelectableText(value.isEmpty ? 'غير مسجل' : value, style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
      ],
    ),
  );

  Future<void> _deleteOrder(DughryOrderRecord order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('حذف الطلب؟',
          style: TextStyle(color: DughryColors.inkText)),
        content: Text('سيتم حذف الطلب ${order.orderId} وتفاصيل المنتجات التابعة له نهائيًا.',
          style: const TextStyle(color: DughryColors.inkText)),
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

  bool _isRestaurantOrder(DughryOrderRecord order) =>
      _restaurantOrderIds.contains(order.orderId);

  Future<List<Map<String, dynamic>>> _loadRestaurantOrderEvents(String orderId) async {
    final rows = await dughryAdminSupabase
        .from('customer_order_events')
        .select('event_type,actor_role,note,created_at')
        .eq('order_id', orderId)
        .order('created_at', ascending: true);
    return (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  String _restaurantEventLabel(String event) {
    const labels = {
      'order_created': 'تم إنشاء الطلب',
      'provider_confirmation_changed': 'تحديث قبول مؤدي الخدمة',
      'preparation_status_changed': 'تحديث حالة التجهيز',
      'delivery_status_changed': 'تحديث حالة التوصيل',
      'customer_order_received': 'تأكيد استلام العميل',
      'customer_payment_update_authorized': 'تأكيد دفع العميل',
      'payment_status_changed': 'تحديث حالة الدفع',
      'commission_updated': 'تحديث العمولة',
      'provider_assigned': 'تعيين المطعم للطلب',
      'admin_approval_changed': 'تحديث مراجعة الإدارة',
    };
    return labels[event] ?? event;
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


  Future<void> _updateProviderAccountStatus(
    RegistrationRequestRecord record,
    RegistrationStatus nextStatus,
  ) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession ||
        !record.role.isProvider ||
        _providerStatusUpdatingIds.contains(record.id)) {
      return;
    }
    final activating = nextStatus == RegistrationStatus.active;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: Text(activating ? 'إعادة تفعيل مقدم الخدمة؟' : 'إيقاف مقدم الخدمة؟',
          style: const TextStyle(color: DughryColors.inkText)),
        content: Text(
          activating
              ? 'سيعود الحساب للعمل والظهور وفق قواعد دليل مقدمي الخدمات.'
              : 'سيتم إيقاف الحساب مؤقتًا وإخفاؤه من الدليل، مع الاحتفاظ ببياناته وسجلاته.',
          style: const TextStyle(color: DughryColors.inkText)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(activating ? 'تأكيد التفعيل' : 'تأكيد الإيقاف')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _providerStatusUpdatingIds.add(record.id));
    try {
      final changed = await dughryAdminSupabase
          .from('registration_requests')
          .update({'status': nextStatus.name})
          .eq('id', record.id)
          .eq('status', record.status.name)
          .select('id');
      if ((changed as List).isEmpty) {
        throw StateError('حالة الحساب تغيرت بالفعل. حدّث الدليل وحاول مرة أخرى.');
      }
      await DughryPortalStore.refreshRemoteRequests();
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(activating
            ? 'تمت إعادة تفعيل مقدم الخدمة وتحديث القائمة من الخادم.'
            : 'تم إيقاف مقدم الخدمة وتحديث القائمة من الخادم.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تعذر تحديث حالة مقدم الخدمة: $error'),
      ));
    } finally {
      if (mounted) setState(() => _providerStatusUpdatingIds.remove(record.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final records = DughryPortalStore.records;
    final pending = records.where((r) => r.status == RegistrationStatus.pendingAdmin).toList();
    // All service-provider roles, including transport drivers, are reviewed
    // and managed here. Transport & Mobility retains its separate trip and
    // financial workflows; this directory handles provider onboarding/status.
    final managedProviders = records
        .where((record) => record.role.isProvider)
        .toList();
    final pendingProviders = managedProviders
        .where((record) => record.status == RegistrationStatus.pendingAdmin)
        .where((record) => _providerRoleFilter != 'restaurantOwner' ||
            record.role == UserRoleType.restaurantOwner)
        .toList();
    final providersCount = managedProviders.length;
    final technicians = managedProviders
        .where((record) => record.role == UserRoleType.technician).length;
    final doctors = managedProviders
        .where((record) => record.role == UserRoleType.doctor).length;
    final drivers = managedProviders
        .where((record) => record.role == UserRoleType.transportProvider).length;
    final merchants = managedProviders.where((record) =>
        record.role != UserRoleType.doctor &&
        record.role != UserRoleType.technician &&
        record.role != UserRoleType.transportProvider).length;
    final pendingListings = DughryMarketplaceStore.listings
        .where((item) => item.status == MarketListingStatus.pending).toList();
    final managedListings = DughryMarketplaceStore.listings
        .where((item) => item.status == MarketListingStatus.approved ||
            item.status == MarketListingStatus.suspended ||
            item.status == MarketListingStatus.sold)
        .toList();
    final orders = DughryAppStateStore.orders;
    final restaurantOrders = orders.where((order) => _restaurantOrderIds.contains(order.orderId)).toList();
    final visibleOrders = _selectedAdminSection == 'restaurants' ? restaurantOrders : orders;
    final restaurantSalesTotal = restaurantOrders.fold<double>(0, (sum, order) => sum + order.totalAmount);
    final restaurantCommissionTotal = restaurantOrders.fold<double>(0, (sum, order) => sum + order.commissionAmount);
    final confirmedCommission = orders
        .where((order) => order.deliveryStatus == 'delivered' && order.paymentStatus == 'confirmed')
        .fold<double>(0, (sum, order) => sum + order.commissionAmount);
    final pendingCommission = orders
        .where((order) => order.paymentStatus != 'confirmed' &&
            (order.adminApprovalStatus == 'approved' || _restaurantOrderIds.contains(order.orderId)))
        .fold<double>(0, (sum, order) => sum + order.commissionAmount);
    final centers = DughryLocationStore.areasForGovernorate(_areaGovId);
    final query = _areaSearchController.text.trim();
    final filteredCenters = query.isEmpty
        ? centers
        : centers.where((center) => center.contains(query)).toList();

    // Keep the complete administration workspace on the approved navy-and-gold
    // palette. This is presentation-only: no admin actions or data flow change.
    return Theme(
      data: DughryColors.unifiedPageTheme,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              DughryColors.skyBackgroundSoft,
              DughryColors.skyBackground,
            ],
          ),
        ),
        child: SafeArea(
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
                      style: TextStyle(color: DughryColors.inkText,
                        fontSize: 18, fontWeight: FontWeight.w900)),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onLogout,
                    icon: const Icon(Icons.logout_rounded, color: DughryColors.inkText, size: 18),
                    label: const Text('تسجيل الخروج',
                      style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DughryColors.inkText,
                      backgroundColor: DughryColors.beigeRaised,
                      side: BorderSide(color: DughryColors.beigeRaised),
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
                  if (DughryPortalStore.isAdminPreviewSession)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: DughryColors.beigeSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: DughryColors.goldPrimary),
                      ),
                      child: const Text(
                        'وضع الإدارة المحلي مفعّل. الطلبات والقرارات المتاحة محليًا تُحفظ على هذا الجهاز فقط، ولا تُرسل إلى الخادم.',
                        style: TextStyle(color: DughryColors.inkText, fontSize: 11),
                      ),
                    ),
                  if (_loadingRemoteRequests)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (_remoteRequestsError != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: DughryColors.beigeSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orangeAccent),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(_remoteRequestsError!, style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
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
                      color: DughryColors.beigeSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: DughryColors.goldPrimary.withValues(alpha: .55)),
                    ),
                    child: const Text(
                      'طلبات مقدمي الخدمات تُحمّل من قاعدة بيانات دوجري. بعض إعدادات الأقسام والطلبات التجارية ما زالت محلية في هذه المرحلة.',
                      style: TextStyle(color: DughryColors.inkText, fontSize: 11, height: 1.5),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    _adminMetric('طلبات الانضمام', '${pending.length}', onTap: _showPendingApplicantsDialog),
                    const SizedBox(width: 6),
                    _adminMetric('إعلانات معلقة', '${pendingListings.length}', onTap: _showPendingListingsDialog),
                    const SizedBox(width: 6),
                    _adminMetric('طلبات العملاء', '${orders.length}', onTap: _loadRemoteRequests),
                    const SizedBox(width: 6),
                    _adminMetric('السوق المفتوح', '${pendingListings.length}', onTap: _showMarketplaceAdminOverview),
                  ]),
                  const SizedBox(height: 18),
                  const SizedBox(height: 14),
                  _adminSectionTitle('اختر القسم الذي تريد إدارته'),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _adminNavigationTile(Icons.people_alt_rounded, 'إدارة العميل', 'customers'),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Expanded(child: _adminNavigationTile(
                            Icons.map_rounded, 'إدارة المحافظات', 'governorates')),
                          const SizedBox(width: 9),
                          Expanded(child: _adminNavigationTile(
                            Icons.location_city_rounded, 'إدارة المدن والمراكز', 'centers')),
                        ],
                      ),
                      const SizedBox(height: 9),
                      _adminNavigationTile(
                        Icons.storefront_rounded, 'إدارة مؤدي الخدمة', 'providers'),
                      const SizedBox(height: 9),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 9,
                        crossAxisSpacing: 9,
                        childAspectRatio: 2.35,
                        children: [
                          _adminNavigationTile(Icons.restaurant_rounded, 'إدارة المطاعم', 'restaurants'),
                          _adminNavigationTile(Icons.local_grocery_store_rounded, 'إدارة السوبر ماركت', 'supermarkets'),
                          _adminNavigationTile(Icons.checkroom_rounded, 'إدارة الملابس', 'clothing'),
                          _adminNavigationTile(Icons.electrical_services_rounded, 'إدارة الأجهزة الكهربائية', 'electrical_appliances'),
                          _adminNavigationTile(Icons.car_repair_rounded, 'إدارة قطع الغيار', 'spare_parts'),
                          _adminNavigationTile(Icons.home_repair_service_rounded, 'إدارة الأدوات والمستلزمات المنزلية', 'home_tools'),
                          _adminNavigationTile(Icons.medical_services_rounded, 'إدارة الأطباء', 'doctors'),
                          _adminNavigationTile(Icons.handyman_rounded, 'إدارة الفنيين والعمال', 'technicians'),
                          _adminNavigationTile(Icons.gavel_rounded, 'إدارة المحامين والاستشارات القانونية', 'lawyers'),
                        ],
                      ),
                      const SizedBox(height: 9),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 9,
                        crossAxisSpacing: 9,
                        childAspectRatio: 2.7,
                        children: [
                          _adminNavigationTile(Icons.shopping_bag_rounded, 'الطلبات والمشتريات', 'orders'),
                          _adminNavigationTile(Icons.inventory_2_rounded, 'السوق والمنتجات والأقسام', 'market'),
                          _adminNavigationTile(Icons.payments_rounded, 'الحسابات والعمولات والتقارير', 'finance'),
                          _adminNavigationTile(Icons.percent_rounded, 'نسب دوجري', 'commission'),
                          _adminNavigationTile(Icons.notifications_active_rounded, 'المتابعة والتنبيهات', 'monitoring'),
                          _adminNavigationTile(Icons.local_taxi_rounded, 'إدارة النقل والمواصلات', 'transport'),
                        ],
                      ),
                    ],
                  ),
                  if (_selectedAdminSection != 'home')
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _selectedAdminSection = 'home'),
                        icon: const Icon(Icons.grid_view_rounded),
                        label: const Text('العودة إلى أيقونات الإدارة'),
                      ),
                    ),
                  if (_selectedAdminSection == 'home')
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 22),
                      child: Text('اختر أيقونة من الأعلى لفتح أدوات القسم فقط.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: DughryColors.inkText)),
                    ),
                  if (_selectedAdminSection == 'market') ...[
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
                    color: DughryColors.beigeSurface,
                    child: Row(children: [
                      Expanded(child: SwitchListTile(
                        dense: true,
                        activeColor: DughryColors.goldBright,
                        title: Text(category.titleAr,
                          style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
                        subtitle: Text(
                          DughryAppStateStore.isCategoryVisible(category.id)
                              ? 'ظاهر للعملاء' : 'مخفي عن العملاء',
                          style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                        value: DughryAppStateStore.isCategoryVisible(category.id),
                        onChanged: (visible) async {
                          await DughryAppStateStore.setCategoryVisibility(category.id, visible);
                          if (mounted) setState(() {});
                        },
                      )),
                      IconButton(
                        tooltip: 'تعديل القسم',
                        onPressed: () => _showCategoryEditor(category),
                        icon: const Icon(Icons.edit_outlined, color: DughryColors.inkText)),
                      IconButton(
                        tooltip: 'حذف القسم',
                        onPressed: () => _deleteCategory(category),
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
                    ]),
                  )),
                  const SizedBox(height: 18),
                  ] ,
                  if (_selectedAdminSection == 'market') ...[
                  _adminSectionTitle('إعلانات سوق دوجري المفتوح'),
                  Text('الإعلانات المعلقة: ${pendingListings.length}',
                    style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                  if (pendingListings.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('لا توجد إعلانات جديدة للمراجعة.',
                        style: TextStyle(color: DughryColors.inkText)),
                    ),
                  ...pendingListings.map((item) => Card(
                    color: DughryColors.beigeSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(item.title, style: const TextStyle(
                          color: DughryColors.inkText, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 4),
                        Text('${item.description}\n${item.sellerName} • ${item.sellerPhone}\n${item.price.toStringAsFixed(0)} ج.م • ${item.governorateAr}',
                          style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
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
                        style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
                    ),
                  ...managedListings.map((item) => Card(
                    color: DughryColors.beigeSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(child: Text(item.title,
                              style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900))),
                            Text(item.status.labelAr,
                              style: const TextStyle(color: DughryColors.goldBright, fontSize: 10, fontWeight: FontWeight.w800)),
                          ]),
                          const SizedBox(height: 4),
                          Text('${item.sellerName} • ${item.price.toStringAsFixed(0)} ج.م • ${item.governorateAr}',
                            style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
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
                  ] ,
                  if (_selectedAdminSection == 'customers') ...[
                  _adminSectionTitle('إدارة العملاء'),
                  Card(
                    color: DughryColors.beigeSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(child: Text(
                              'العملاء المعروضون: ${_customers.length}',
                              style: const TextStyle(
                                color: DughryColors.royalNavyDeep,
                                fontSize: 16, fontWeight: FontWeight.w900),
                            )),
                            IconButton(
                              tooltip: 'تحديث القائمة',
                              onPressed: _loadingCustomers ? null : _loadCustomers,
                              icon: const Icon(Icons.refresh, color: DughryColors.goldBright),
                            ),
                          ]),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _customerSearchController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (value) {
                              _customerSearchTerm = value.trim();
                              _loadCustomers();
                            },
                            style: const TextStyle(
                              color: DughryColors.inkText, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'اكتب اسم العميل أو رقم الهاتف ثم اضغط بحث',
                              hintStyle: const TextStyle(
                                color: DughryColors.inkText, fontSize: 12),
                              prefixIcon: const Icon(Icons.search, color: DughryColors.goldBright),
                              suffixIcon: _customerSearchController.text.isEmpty
                                  ? IconButton(
                                      tooltip: 'بحث',
                                      onPressed: () {
                                        _customerSearchTerm = _customerSearchController.text.trim();
                                        _loadCustomers();
                                      },
                                      icon: const Icon(Icons.arrow_forward_rounded,
                                        color: DughryColors.goldBright))
                                  : IconButton(
                                      tooltip: 'مسح البحث',
                                      onPressed: () {
                                        _customerSearchController.clear();
                                        _customerSearchTerm = '';
                                        _loadCustomers();
                                      },
                                      icon: const Icon(Icons.close)),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 14),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: DughryColors.borderSubtle)),
                            ),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            value: _customerStatusFilter,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'تصفية حسب حالة الحساب',
                              labelStyle: const TextStyle(
                                color: DughryColors.inkText, fontSize: 13),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: DughryColors.borderSubtle)),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'all', child: Text('كل العملاء')),
                              DropdownMenuItem(value: 'active', child: Text('الحسابات النشطة')),
                              DropdownMenuItem(value: 'suspended', child: Text('الحسابات الموقوفة')),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              _customerStatusFilter = value;
                              _loadCustomers();
                            },
                          ),
                          const SizedBox(height: 10),
                          if (_loadingCustomers) const LinearProgressIndicator(),
                          if (_customersError != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_customersError!,
                                    style: const TextStyle(
                                      color: Colors.deepOrange, fontSize: 13, height: 1.4)),
                                  TextButton.icon(
                                    onPressed: _loadingCustomers ? null : _loadCustomers,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: const Text('إعادة تحميل العملاء'),
                                  ),
                                ],
                              ),
                            ),
                          Builder(builder: (context) {
                            final visibleCustomers = _customers;
                            if (visibleCustomers.isEmpty &&
                                !_loadingCustomers &&
                                _customersError == null) {
                              final hasCustomerFilter =
                                  _customerSearchTerm.trim().isNotEmpty ||
                                  _customerStatusFilter != 'all';
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 18),
                                child: Center(child: Text(
                                  hasCustomerFilter
                                      ? 'لا توجد نتائج مطابقة للبحث أو التصفية.'
                                      : 'لا توجد حسابات عملاء مسجلة حتى الآن.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: DughryColors.inkText, fontSize: 14, height: 1.5),
                                )),
                              );
                            }
                            return Column(
                              children: visibleCustomers.map((customer) => Card(
                                margin: const EdgeInsets.only(top: 9),
                                color: Colors.white,
                                elevation: 1,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(13),
                                  side: BorderSide(color: DughryColors.borderSubtle)),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(13),
                                  onTap: () => _showCustomerDetails(customer),
                                  child: Padding(
                                    padding: const EdgeInsets.all(11),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        FutureBuilder<String?>(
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
                                            radius: 25,
                                            backgroundColor: DughryColors.beigeRaised,
                                            backgroundImage: snapshot.data == null
                                                ? null : NetworkImage(snapshot.data!),
                                            child: snapshot.data == null
                                                ? const Icon(Icons.person_outline,
                                                    color: DughryColors.inkText, size: 25)
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(width: 11),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                customer['full_name']?.toString().trim().isNotEmpty == true
                                                    ? customer['full_name'].toString()
                                                    : 'بدون اسم',
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: DughryColors.royalNavyDeep,
                                                  fontSize: 14, fontWeight: FontWeight.w900),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(customer['phone']?.toString() ?? 'لا يوجد هاتف',
                                                style: const TextStyle(
                                                  color: DughryColors.inkText, fontSize: 13)),
                                              const SizedBox(height: 3),
                                              Text(
                                                '${customer['governorate_ar'] ?? ''} • ${customer['center_ar'] ?? ''}',
                                                maxLines: 2,
                                                style: const TextStyle(
                                                  color: DughryColors.inkText,
                                                  fontSize: 12, height: 1.35),
                                              ),
                                              const SizedBox(height: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 9, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: customer['account_status'] == 'suspended'
                                                      ? const Color(0xFFFFE8D8)
                                                      : const Color(0xFFE2F3E9),
                                                  borderRadius: BorderRadius.circular(20),
                                                ),
                                                child: Text(
                                                  customer['account_status'] == 'suspended'
                                                      ? 'موقوف مؤقتًا' : 'نشط',
                                                  style: TextStyle(
                                                    color: customer['account_status'] == 'suspended'
                                                        ? const Color(0xFF9A3D16)
                                                        : const Color(0xFF17643C),
                                                    fontSize: 11, fontWeight: FontWeight.w800),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: 'فتح ملف العميل',
                                              visualDensity: VisualDensity.compact,
                                              onPressed: () => _showCustomerDetails(customer),
                                              icon: const Icon(Icons.folder_open_outlined,
                                                color: DughryColors.goldBright),
                                            ),
                                            IconButton(
                                              tooltip: customer['account_status'] == 'suspended'
                                                  ? 'إعادة تفعيل الحساب' : 'إيقاف الحساب مؤقتًا',
                                              visualDensity: VisualDensity.compact,
                                              onPressed: (_loadingCustomers || _loadingMoreCustomers)
                                                  ? null : () => _setCustomerStatus(customer),
                                              icon: Icon(
                                                customer['account_status'] == 'suspended'
                                                    ? Icons.lock_open_rounded : Icons.block_rounded,
                                                color: customer['account_status'] == 'suspended'
                                                    ? const Color(0xFF238451) : Colors.deepOrange,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )).toList(),
                            );
                          }),
                          if (_hasMoreCustomers) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _loadingMoreCustomers || _loadingCustomers
                                    ? null : () => _loadCustomers(loadMore: true),
                                icon: _loadingMoreCustomers
                                    ? const SizedBox(
                                        width: 16, height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.expand_more_rounded),
                                label: Text(_loadingMoreCustomers
                                    ? 'جارٍ تحميل المزيد...' : 'تحميل 20 عميلًا إضافيًا'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ] ,
                  if (_selectedAdminSection == 'orders' || _selectedAdminSection == 'restaurants' || _selectedAdminSection == 'supermarkets' || _selectedAdminSection == 'clothing' || _selectedAdminSection == 'electrical_appliances' || _selectedAdminSection == 'spare_parts' || _selectedAdminSection == 'home_tools' || _selectedAdminSection == 'doctors' || _selectedAdminSection == 'technicians' || _selectedAdminSection == 'lawyers' || _selectedAdminSection == 'finance' || _selectedAdminSection == 'commission' || _selectedAdminSection == 'monitoring' || _selectedAdminSection == 'transport') ...[
                  _adminSectionTitle(_selectedAdminSection == 'restaurants' ? 'إدارة المطاعم المستقلة — الطلبات والعمولات والحركة' : _selectedAdminSection == 'supermarkets' ? 'إدارة السوبر ماركت — المتاجر والمنتجات' : _selectedAdminSection == 'clothing' ? 'إدارة الملابس — المتاجر والبضاعة والطلبات' : _selectedAdminSection == 'electrical_appliances' ? 'إدارة الأجهزة الكهربائية — المتاجر والبضاعة والطلبات' : _selectedAdminSection == 'spare_parts' ? 'إدارة قطع الغيار — المتاجر والبضاعة والطلبات' : _selectedAdminSection == 'home_tools' ? 'إدارة الأدوات والمستلزمات المنزلية — المتاجر والبضاعة والطلبات' : _selectedAdminSection == 'doctors' ? 'إدارة الأطباء والحجوزات الطبية' : _selectedAdminSection == 'technicians' ? 'إدارة الفنيين والعمال وطلبات الصيانة' : _selectedAdminSection == 'lawyers' ? 'إدارة المحامين والاستشارات القانونية' : _selectedAdminSection == 'finance' ? 'الحسابات والعمولات والتقارير' : _selectedAdminSection == 'commission' ? 'إعدادات نسب دوجري' : _selectedAdminSection == 'monitoring' ? 'مركز المتابعة والتنبيهات وحساب عمولة دوجري' : _selectedAdminSection == 'transport' ? 'إدارة النقل والمواصلات — كشف السائقين والتسويات' : 'طلبات العملاء ومتابعتها'),
                  if (_selectedAdminSection == 'supermarkets')
                    const _DughrySupermarketAdminPanel(),
                  if (_selectedAdminSection == 'clothing')
                    const _DughryClothingAdminPanel(),
                  if (_selectedAdminSection == 'electrical_appliances')
                    const _DughryElectricalAppliancesAdminPanel(),
                  if (_selectedAdminSection == 'spare_parts')
                    const _DughrySparePartsAdminPanel(),
                  if (_selectedAdminSection == 'home_tools')
                    const _DughryHomeToolsAdminPanel(),
                  if (_selectedAdminSection == 'doctors')
                    const _DughryProfessionalDepartmentAdminPanel(role: UserRoleType.doctor, categoryKey: 'doctor_booking', title: 'إدارة الأطباء'),
                  if (_selectedAdminSection == 'technicians')
                    const _DughryProfessionalDepartmentAdminPanel(role: UserRoleType.technician, categoryKey: 'technicians', title: 'إدارة الفنيين والعمال'),
                  if (_selectedAdminSection == 'lawyers')
                    const _DughryProfessionalDepartmentAdminPanel(role: UserRoleType.lawyer, categoryKey: 'lawyers', title: 'إدارة المحامين'),
                  if (_selectedAdminSection == 'restaurants') ...[
                    const _DughryRestaurantAccountsPanel(),
                    const SizedBox(height: 8),
                    Row(children: [
                      _adminMetric('عدد الطلبات', restaurantOrders.length.toString()),
                      const SizedBox(width: 6),
                      _adminMetric('إجمالي المبيعات', restaurantSalesTotal.toStringAsFixed(2) + ' ج.م'),
                      const SizedBox(width: 6),
                      _adminMetric('عمولة دوجري المحفوظة', restaurantCommissionTotal.toStringAsFixed(2) + ' ج.م'),
                    ]),
                    const SizedBox(height: 8),
                    const _DughryRestaurantCommissionPanel(),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: Text('طلبات المطاعم: ${restaurantOrders.length}', style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900))),
                      TextButton.icon(onPressed: _loadingRemoteOrders ? null : _refreshAdminOrders, icon: const Icon(Icons.refresh_rounded), label: const Text('تحديث')),
                    ]),
                  ],
                  if (_selectedAdminSection == 'monitoring') _buildMonitoringPanel(),
                  if (_selectedAdminSection == 'transport') const TransportAdminManagementPanel(),
                  if (_selectedAdminSection == 'finance')
                    const _DughryAdminFinancePanel(),
                  if (_selectedAdminSection == 'commission')
                    const _DughryAdminCommissionPanel(),
                  if (_selectedAdminSection == 'orders' || _selectedAdminSection == 'restaurants') ...[
                  if (_selectedAdminSection == 'orders') Row(children: [
                    const Expanded(child: Text('قائمة الطلبات المحفوظة على الخادم', style: TextStyle(color: DughryColors.inkText, fontSize: 11))),
                    TextButton.icon(
                      onPressed: _loadingRemoteOrders ? null : _refreshAdminOrders,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('تحديث الطلبات'),
                    ),
                  ]),
                  if (_loadingRemoteOrders) const LinearProgressIndicator(),
                  if (_remoteOrdersError != null) Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_remoteOrdersError!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 11)),
                  ),
                  if (visibleOrders.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(_selectedAdminSection == 'restaurants' ? 'لا توجد طلبات مطاعم مسجلة حتى الآن.' : 'لا توجد طلبات مسجلة على خادم دوجري حتى الآن.',
                        style: TextStyle(color: DughryColors.inkText)),
                    ),
                  ...visibleOrders.map((order) => Card(
                    color: DughryColors.beigeSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text('طلب ${order.orderId}',
                            style: const TextStyle(color: DughryColors.inkText,
                              fontWeight: FontWeight.w900))),
                          Text('${order.totalAmount.toStringAsFixed(2)} ج.م',
                            style: const TextStyle(color: DughryColors.goldBright,
                              fontWeight: FontWeight.w900)),
                        ]),
                        const SizedBox(height: 6),
                        Text('العميل: ${order.customerFullName.isEmpty ? 'طلب قديم' : order.customerFullName} • ${order.customerPhone}\nالعنوان: ${order.addressText}\n${order.summaryText}\nالمحافظة: ${order.governorateAr}\n${_isRestaurantOrder(order) ? 'إشراف دوجري: متابعة فقط' : 'موافقة الإدارة: ${order.adminApprovalStatus == 'approved' ? 'مقبول' : order.adminApprovalStatus == 'rejected' ? 'مرفوض' : 'بانتظار المراجعة'}'}\nالتجهيز: ${order.preparationStatus}\nالتسليم: ${order.deliveryStatus}\nالدفع: ${order.paymentStatus}\nتأكيد العميل للدفع: ${order.customerPaidAt == null ? 'لم يؤكد' : 'مؤكد'} • تأكيد التاجر للتحصيل: ${order.merchantPaidAt == null ? 'لم يؤكد' : 'مؤكد'}\nحالة استلام العميل: ${order.customerReceivedAt == null ? 'لم يؤكد' : 'مؤكد'}\nالحالة: ${order.statusText}',
                          style: const TextStyle(color: DughryColors.inkText, fontSize: 11, height: 1.5)),
                        const SizedBox(height: 6),
                        Wrap(spacing: 4, runSpacing: 2, children: [
                          if (!_isRestaurantOrder(order)) ...[
TextButton(
                            onPressed: order.adminApprovalStatus == 'approved' ? null : () => _saveOrderChanges(order.orderId, {
                              'admin_approval_status': 'approved',
                              'status_text': 'تمت موافقة الإدارة',
                            }),
                            child: const Text('موافقة')),
                          TextButton(
                            onPressed: order.adminApprovalStatus == 'rejected' ? null : () => _saveOrderChanges(order.orderId, {
                              'admin_approval_status': 'rejected',
                              'status_text': 'رفضت الإدارة الطلب',
                            }),
                            child: const Text('رفض'))
                           ],
                          TextButton(
                            onPressed: !_isRestaurantOrder(order) && order.adminApprovalStatus != 'approved' ? null : () => _saveOrderChanges(order.orderId, {
                              'preparation_status': 'preparing',
                              'status_text': 'قيد التجهيز',
                            }),
                            child: const Text('قيد التجهيز')),
                          TextButton(
                            onPressed: !_isRestaurantOrder(order) && order.adminApprovalStatus != 'approved' ? null : () => _saveOrderChanges(order.orderId, {
                              'preparation_status': 'ready',
                              'status_text': 'تم التجهيز',
                            }),
                            child: const Text('جاهز')),
                          TextButton(
                            onPressed: order.preparationStatus != 'ready' ? null : () => _saveOrderChanges(order.orderId, {
                              'delivery_status': 'out_for_delivery',
                              'status_text': 'خرج للتسليم',
                            }),
                            child: const Text('خرج للتسليم')),
                          TextButton(
                            onPressed: order.deliveryStatus != 'out_for_delivery' ? null : () => _saveOrderChanges(order.orderId, {
                              'delivery_status': 'delivered',
                              'status_text': 'تم التسليم',
                            }),
                            child: const Text('تم التسليم')),
                          TextButton.icon(
                            onPressed: () => _deleteOrder(order),
                            icon: const Icon(Icons.delete_outline_rounded, color: DughryColors.crimsonRed),
                            label: const Text('حذف الطلب', style: TextStyle(color: DughryColors.crimsonRed)),
                          ),
                          const SizedBox.shrink(),
                        ]),
                        Text('نسبة دوجري: ${order.commissionRate.toStringAsFixed(2)}% • المستحق: ${order.commissionAmount.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800)),
                        if (_selectedAdminSection == 'restaurants')
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: const Text('سجل حركة الطلب', style: TextStyle(color: DughryColors.inkText, fontSize: 12, fontWeight: FontWeight.w800)),
                            children: [
                              FutureBuilder<List<Map<String, dynamic>>>(
                                future: _loadRestaurantOrderEvents(order.orderId),
                                builder: (context, snapshot) {
                                  if (snapshot.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(10), child: LinearProgressIndicator());
                                  if (snapshot.hasError) return Padding(padding: const EdgeInsets.all(8), child: Text('تعذر تحميل سجل الحركة: ${snapshot.error}', style: const TextStyle(color: DughryColors.inkText, fontSize: 10)));
                                  final events = snapshot.data ?? const [];
                                  if (events.isEmpty) return const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد حركات مسجلة لهذا الطلب.', style: TextStyle(color: DughryColors.inkText, fontSize: 10)));
                                  return Column(children: events.map((event) {
                                    final at = DateTime.tryParse(event['created_at']?.toString() ?? '')?.toLocal();
                                    final label = (event['note']?.toString().trim().isNotEmpty ?? false) ? event['note'].toString() : _restaurantEventLabel(event['event_type']?.toString() ?? '');
                                    return ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(label, style: const TextStyle(color: DughryColors.inkText, fontSize: 11)), subtitle: Text('${event['actor_role'] ?? '—'} • ${at?.toString().substring(0, 16) ?? '—'}', style: const TextStyle(color: DughryColors.inkText, fontSize: 9)));
                                  }).toList());
                                },
                              ),
                            ],
                          ),
                      ]),
                    ),
                  )),
                  ],
                  const SizedBox(height: 18),
                  ] ,
                  if (_selectedAdminSection == 'governorates') ...[
                  _adminSectionTitle('إدارة المحافظات — فتح وإغلاق'),
                  ...DughryLocationStore.governorates.map((gov) => SwitchListTile(
                    dense: true,
                    activeColor: DughryColors.goldBright,
                    title: Text(gov.nameAr,
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
                    subtitle: Text(DughryLocationStore.governorateAvailabilityLabel(gov),
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                    value: DughryLocationStore.isGovernorateAvailable(gov),
                    onChanged: (value) async {
                      await DughryLocationStore.setGovernorateAvailability(gov.id, value);
                      if (mounted) setState(() {});
                    },
                  )),
                  const SizedBox(height: 10),
                  ] ,
                  if (_selectedAdminSection == 'centers') ...[
                  _adminSectionTitle('إدارة المراكز والمدن'),
                  DropdownButtonFormField<String>(
                    value: _areaGovId,
                    dropdownColor: DughryColors.beigeSurface,
                    decoration: const InputDecoration(
                      labelText: 'اختر المحافظة',
                      filled: true, fillColor: DughryColors.beigeSurface),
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
                    style: const TextStyle(color: DughryColors.inkText, fontSize: 12),
                    decoration: InputDecoration(
                      hintText: 'ابحث عن مركز أو مدينة',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: query.isEmpty ? null : IconButton(
                        onPressed: () { _areaSearchController.clear(); setState(() {}); },
                        icon: const Icon(Icons.close, size: 18)),
                      filled: true, fillColor: DughryColors.beigeSurface),
                  ),
                  Text('عدد الاختيارات: ${centers.length}',
                    style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                  if (filteredCenters.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('لا توجد مراكز مسجلة لهذه المحافظة.',
                        style: TextStyle(color: DughryColors.inkText)),
                    ),
                  ...filteredCenters.map((center) => SwitchListTile(
                    dense: true,
                    activeColor: DughryColors.goldBright,
                    title: Text(center, style: const TextStyle(
                      color: DughryColors.inkText, fontSize: 12)),
                    subtitle: Text(
                      DughryLocationStore.isCenterAvailable(_areaGovId, center)
                          ? 'متاح للعملاء' : 'مغلق / قريباً',
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                    value: DughryLocationStore.isCenterAvailable(_areaGovId, center),
                    onChanged: (enabled) async {
                      await DughryLocationStore.setCenterAvailability(_areaGovId, center, enabled);
                      if (mounted) setState(() {});
                    },
                  )),
                  const SizedBox(height: 18),
                  ] ,
                  if (_selectedAdminSection == 'providers') ...[
                  _adminSectionTitle('طلبات تعديل بيانات مقدمي الخدمات'),
                  if (_pendingProfileChanges.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('لا توجد تعديلات بيانات معلقة حالياً.',
                        style: TextStyle(color: DughryColors.inkText)),
                    ),
                  ..._pendingProfileChanges.map((change) {
                    final data = Map<String, dynamic>.from(
                      change['requested_changes'] as Map);
                    return Card(
                      color: DughryColors.beigeSurface,
                      child: ListTile(
                        onTap: () => _reviewProviderProfileChange(change),
                        title: Text(data['full_name'] as String? ?? 'مقدم خدمة',
                          style: const TextStyle(color: DughryColors.inkText,
                            fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          '${data['phone'] ?? ''} • ${data['primary_detail'] ?? ''}',
                          style: const TextStyle(color: DughryColors.inkText,
                            fontSize: 11)),
                        trailing: const Icon(Icons.rate_review_outlined,
                          color: DughryColors.goldBright),
                      ),
                    );
                  }),
                  _adminSectionTitle('طلبات انضمام مقدمي الخدمات'),
                  Text('طلبات معلقة: ${pendingProviders.length}',
                    style: const TextStyle(color: DughryColors.inkText,
                      fontSize: 11)),
                  if (pendingProviders.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('لا توجد طلبات انضمام معلقة حالياً.',
                        style: TextStyle(color: DughryColors.inkText)),
                    ),
                  ...pendingProviders.map((record) => Card(
                    color: DughryColors.beigeSurface,
                    child: ListTile(
                      onTap: () => _reviewApplicant(record),
                      title: Text(record.fullName, style: const TextStyle(
                        color: DughryColors.inkText,
                        fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        '${record.role.labelAr} • ${record.phone}\n'
                        '${record.governorateAr} • ${record.addressOrCenter}',
                        style: const TextStyle(color: DughryColors.inkText,
                          fontSize: 11)),
                      isThreeLine: true,
                      trailing: const Icon(Icons.visibility_rounded,
                        color: DughryColors.goldBright),
                    ),
                  )),
                  _adminSectionTitle(_providerRoleFilter == 'restaurantOwner'
                      ? 'إدارة المطاعم — حسابات المطاعم'
                      : 'دليل مقدمي الخدمات والحسابات'),
                  Row(children: [
                    Expanded(child: Text(
                      'الإجمالي: $providersCount • التجار: $merchants • '
                      'الأطباء: $doctors • الفنيون: $technicians • السائقون: $drivers',
                      style: const TextStyle(color: DughryColors.inkText,
                        fontSize: 11, fontWeight: FontWeight.w800))),
                    IconButton(
                      tooltip: 'تحديث الدليل من الخادم',
                      onPressed: !DughryPortalStore.isAdminAuthenticated ||
                              DughryPortalStore.isAdminPreviewSession ||
                              _loadingRemoteRequests
                          ? null
                          : () async {
                              setState(() => _loadingRemoteRequests = true);
                              try {
                                await DughryPortalStore.refreshRemoteRequests();
                                if (mounted) setState(() {});
                              } catch (error) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content:
                                      Text('تعذر تحديث الدليل: $error')));
                                }
                              } finally {
                                if (mounted) {
                                  setState(() => _loadingRemoteRequests = false);
                                }
                              }
                            },
                      icon: const Icon(Icons.refresh_rounded,
                        color: DughryColors.goldBright),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _providerSearchController,
                    onChanged: (_) => setState(() => _providerVisibleLimit = 20),
                    style: const TextStyle(color: DughryColors.inkText,
                      fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'ابحث باسم مقدم الخدمة أو رقم الهاتف',
                      prefixIcon: const Icon(Icons.search,
                        color: DughryColors.goldBright),
                      suffixIcon: _providerSearchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'مسح البحث',
                              onPressed: () {
                                _providerSearchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close)),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: DropdownButtonFormField<String>(
                      value: _providerRoleFilter,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'نوع مقدم الخدمة',
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8)),
                      items: const [
                        DropdownMenuItem(value: 'all',
                          child: Text('كل الأنواع')),
                        DropdownMenuItem(value: 'merchant',
                          child: Text('التجار')),
                        DropdownMenuItem(value: 'restaurantOwner',
                          child: Text('أصحاب المطاعم')),
                        DropdownMenuItem(value: 'doctor',
                          child: Text('الأطباء')),
                        DropdownMenuItem(value: 'technician',
                          child: Text('الفنيون')),
                        DropdownMenuItem(value: 'transportProvider',
                          child: Text('السائقون')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _providerRoleFilter = value;
                            _providerVisibleLimit = 20;
                          });
                        }
                      },
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: DropdownButtonFormField<String>(
                      value: _providerStatusFilter,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'حالة الحساب',
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8)),
                      items: const [
                        DropdownMenuItem(value: 'all',
                          child: Text('كل الحالات')),
                        DropdownMenuItem(value: 'active',
                          child: Text('نشط')),
                        DropdownMenuItem(value: 'suspended',
                          child: Text('موقوف')),
                        DropdownMenuItem(value: 'pending',
                          child: Text('معلق')),
                        DropdownMenuItem(value: 'rejected',
                          child: Text('مرفوض')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _providerStatusFilter = value;
                            _providerVisibleLimit = 20;
                          });
                        }
                      },
                    )),
                  ]),
                  const SizedBox(height: 8),
                  Builder(builder: (context) {
                    String normalize(String value) => value.toLowerCase()
                        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
                        .replaceAll('أ', 'ا')
                        .replaceAll('إ', 'ا')
                        .replaceAll('آ', 'ا')
                        .replaceAll('ى', 'ي')
                        .replaceAll('ة', 'ه');
                    final term = normalize(_providerSearchController.text.trim());
                    final filtered = managedProviders.where((record) {
                      final isDoctor = record.role == UserRoleType.doctor;
                      final isTechnician =
                          record.role == UserRoleType.technician;
                      final isDriver =
                          record.role == UserRoleType.transportProvider;
                      final isMerchant =
                          !isDoctor && !isTechnician && !isDriver &&
                          record.role != UserRoleType.restaurantOwner;
                      final roleMatch = _providerRoleFilter == 'all' ||
                          (_providerRoleFilter == 'doctor' && isDoctor) ||
                          (_providerRoleFilter == 'technician' &&
                              isTechnician) ||
                          (_providerRoleFilter == 'transportProvider' &&
                              isDriver) ||
                          (_providerRoleFilter == 'merchant' && isMerchant) ||
                          (_providerRoleFilter == 'restaurantOwner' &&
                              record.role == UserRoleType.restaurantOwner);
                      final statusMatch = _providerStatusFilter == 'all' ||
                          (_providerStatusFilter == 'pending' &&
                              record.status ==
                                  RegistrationStatus.pendingAdmin) ||
                          (_providerStatusFilter == 'active' &&
                              record.status == RegistrationStatus.active) ||
                          (_providerStatusFilter == 'suspended' &&
                              record.status == RegistrationStatus.suspended) ||
                          (_providerStatusFilter == 'rejected' &&
                              record.status == RegistrationStatus.rejected);
                      final textMatch = term.isEmpty ||
                          normalize(record.fullName).contains(term) ||
                          normalize(record.phone).contains(term);
                      return roleMatch && statusMatch && textMatch;
                    }).toList();
                    // Render a bounded page instead of building every provider card
                    // at once inside the parent ListView. Large directories can otherwise
                    // create a very heavy widget tree during scrolling on low-memory phones.
                    final visibleFiltered = filtered.take(_providerVisibleLimit).toList();
                    final active = visibleFiltered.where((r) =>
                        r.status == RegistrationStatus.active).toList();
                    final suspended = visibleFiltered.where((r) =>
                        r.status == RegistrationStatus.suspended).toList();
                    final pending = visibleFiltered.where((r) =>
                        r.status == RegistrationStatus.pendingAdmin).toList();
                    final rejected = visibleFiltered.where((r) =>
                        r.status == RegistrationStatus.rejected).toList();

                    Widget providerCard(RegistrationRequestRecord record) {
                      final busy = _providerStatusUpdatingIds.contains(record.id);
                      final isActive = record.status == RegistrationStatus.active;
                      final isSuspended = record.status == RegistrationStatus.suspended;
                      final isPending = record.status == RegistrationStatus.pendingAdmin;
                      final statusLabel = isActive ? 'نشط' : isSuspended ? 'موقوف' : isPending ? 'بانتظار المراجعة' : 'مرفوض';
                      final statusColor = isActive ? const Color(0xFF287A58) : isSuspended ? Colors.deepOrange : isPending ? DughryColors.goldBright : Colors.redAccent;
                      final detail = record.primaryDetail.trim().isEmpty ? 'التفاصيل غير مسجلة' : record.primaryDetail.trim();
                      return Card(
                        color: DughryColors.beigeSurface,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _showProviderDetails(record),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      record.role == UserRoleType.doctor
                                          ? Icons.medical_services_rounded
                                          : record.role == UserRoleType.technician
                                              ? Icons.handyman_rounded
                                              : record.role == UserRoleType.transportProvider
                                                  ? Icons.local_taxi_rounded
                                                  : Icons.storefront_rounded,
                                      color: DughryColors.goldBright,
                                      size: 19,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(record.fullName,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: DughryColors.inkText,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                Text(record.role.labelAr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: DughryColors.goldBright,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800)),
                                const SizedBox(height: 3),
                                Text(detail,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: DughryColors.inkText,
                                    fontSize: 10)),
                                const SizedBox(height: 3),
                                Text(record.phone,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: DughryColors.inkText,
                                    fontSize: 10)),
                                Text('${record.governorateAr} • ${record.addressOrCenter}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: DughryColors.inkText,
                                    fontSize: 9)),
                                const SizedBox(height: 7),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: .12),
                                    borderRadius: BorderRadius.circular(8)),
                                  child: Text(statusLabel,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900)),
                                ),
                                const SizedBox(height: 4),
                                Text('اضغط لعرض الخدمات والأسعار',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: DughryColors.royalNavyDeep.withValues(alpha: .8),
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700)),
                                if (isActive || isSuspended) ...[
                                  const SizedBox(height: 3),
                                  TextButton(
                                    onPressed: busy ||
                                            !DughryPortalStore.isAdminAuthenticated ||
                                            DughryPortalStore.isAdminPreviewSession
                                        ? null
                                        : () => _updateProviderAccountStatus(
                                            record,
                                            isActive
                                                ? RegistrationStatus.suspended
                                                : RegistrationStatus.active),
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(vertical: 2)),
                                    child: busy
                                        ? const SizedBox(width: 15, height: 15,
                                            child: CircularProgressIndicator(strokeWidth: 2))
                                        : Text(isActive ? 'إيقاف مؤقت' : 'إعادة تفعيل',
                                            style: TextStyle(
                                              color: isActive ? Colors.redAccent : const Color(0xFF287A58),
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    Widget providerGrid(List<RegistrationRequestRecord> records) {
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final cardWidth = (constraints.maxWidth - 8) / 2;
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: records.map((record) => SizedBox(
                              width: cardWidth,
                              child: providerCard(record),
                            )).toList(),
                          );
                        },
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('نتائج البحث والتصفية: ${filtered.length}',
                          style: const TextStyle(
                            color: DughryColors.inkText, fontSize: 11)),
                        if (filtered.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(14),
                            child: Text('لا توجد نتائج مطابقة.',
                              style: TextStyle(
                                color: DughryColors.inkText)))
                        else ...[
                          if (pending.isNotEmpty) ...[
                            _adminSectionTitle('طلبات معلقة ضمن النتائج'),
                            providerGrid(pending),
                          ],
                          if (active.isNotEmpty) ...[
                            _adminSectionTitle('الحسابات النشطة'),
                            providerGrid(active),
                          ],
                          if (suspended.isNotEmpty) ...[
                            _adminSectionTitle('الحسابات الموقوفة'),
                            providerGrid(suspended),
                          ],
                          if (rejected.isNotEmpty) ...[
                            _adminSectionTitle('الطلبات المرفوضة'),
                            providerGrid(rejected),
                          ],
                        ],
                        if (visibleFiltered.length < filtered.length) ...[
                          const SizedBox(height: 12),
                          Center(
                            child: OutlinedButton.icon(
                              onPressed: () => setState(() {
                                _providerVisibleLimit =
                                    (_providerVisibleLimit + 20).clamp(20, filtered.length).toInt();
                              }),
                              icon: const Icon(Icons.expand_more_rounded),
                              label: Text('عرض المزيد (${filtered.length - visibleFiltered.length} متبقٍ)'),
                            ),
                          ),
                        ],
                      ],
                    );
                  }),
                  ],
                  const SizedBox(height: 22),
                ],
              ),
            ),
          ],
        ),
          ),
        ),
      ),
    );
  }

  Widget _adminSectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 4),
    child: Text(title, style: const TextStyle(
      color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 14)),
  );

  Widget _adminNavigationTile(IconData icon, String label, String section) {
    final selected = _selectedAdminSection == section;
    return Material(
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
    _activeRole = DughryPortalStore.isAdminAuthenticated
        ? UserRoleType.admin
        : widget.initialRole;
    _loadPublicProviders();
    _restoreProviderRoleFromServer();
    if (DughryCustomerAuthStore.isSignedIn) {
      unawaited(_refreshCustomerOrdersForBadge());
    }
  }

  Future<void> _restoreProviderRoleFromServer() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null || DughryPortalStore.isAdminAuthenticated) return;
    try {
      final applications = await dughrySupabase
          .from('registration_requests')
          .select('id,role,provider_type')
          .eq('user_id', user.id)
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .limit(20);
      for (final raw in applications as List) {
        final row = Map<String, dynamic>.from(raw as Map);
        String? categoryKey;
        if (row['provider_type'] == 'merchant' || row['role'] == 'merchant') {
          final directory = await dughrySupabase
              .from('provider_directory')
              .select('category_key')
              .eq('provider_id', row['id'] as String)
              .maybeSingle();
          categoryKey = directory?['category_key'] as String?;
        }
        final role = UserRoleType.fromProviderRecord(
          providerType: row['provider_type'] as String?,
          storedRole: row['role'] as String?,
          categoryKey: categoryKey,
        );
        if (role != null && role != UserRoleType.merchant) {
          if (mounted && !DughryPortalStore.isAdminAuthenticated) {
            setState(() => _activeRole = role);
          }
          return;
        }
      }
    } catch (error) {
      debugPrint('DUGHRY server provider role restore skipped: $error');
    }
  }

  Future<void> _refreshCustomerOrdersForBadge() async {
    if (!DughryCustomerAuthStore.isSignedIn) return;
    try {
      await DughryAppStateStore.refreshCustomerOrders();
      if (mounted) setState(() {});
    } catch (error) {
      debugPrint('DUGHRY customer order badge refresh skipped: $error');
    }
  }

  Future<void> _loadPublicProviders() async {
    // Do not download the full provider directory or catalogue at dashboard
    // startup. Category screens request only the providers they need.
    try {
      if (dughrySupabase.auth.currentUser != null ||
          dughryAdminSupabase.auth.currentUser != null) {
        await DughryNotificationStore.startRealtime();
      }
    } catch (error) {
      // Supabase may not be initialized in local preview/widget-test contexts.
      debugPrint('DUGHRY realtime startup skipped: $error');
    }
  }

  Future<void> _showAdminLoginDialog() async {
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    var isLoading = false;
    String? errorText;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: DughryColors.skyBackground,
          title: const Text(
            'دخول لوحة إدارة دوجري',
            style: TextStyle(color: DughryColors.inkText),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'سجّل الدخول بالبريد وكلمة المرور لحساب الإدارة المعتمد.',
                style: TextStyle(color: DughryColors.inkText),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                style: const TextStyle(color: DughryColors.inkText),
                decoration: const InputDecoration(
                  labelText: 'البريد الإلكتروني',
                  filled: true,
                  fillColor: DughryColors.beigeSurface,
                  labelStyle: TextStyle(color: DughryColors.inkText),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: DughryColors.beigeRaised),
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: DughryColors.goldPrimary, width: 1.5),
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: passwordController,
                obscureText: true,
                textDirection: TextDirection.ltr,
                style: const TextStyle(color: DughryColors.textLight),
                decoration: const InputDecoration(
                  labelText: 'كلمة المرور',
                  filled: true,
                  fillColor: DughryColors.royalNavySurface,
                  labelStyle: TextStyle(color: DughryColors.textSecondary),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: DughryColors.borderSubtle),
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: DughryColors.goldBright, width: 1.5),
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                ),
                onSubmitted: (_) async {
                  if (isLoading) return;
                  setDialogState(() { isLoading = true; errorText = null; });
                  try {
                    await DughryPortalStore.signInAdmin(
                      email: emailController.text,
                      password: passwordController.text,
                    );
                    if (dialogContext.mounted) Navigator.pop(dialogContext, 'admin');
                  } catch (error) {
                    setDialogState(() {
                      isLoading = false;
                      errorText = error.toString().replaceFirst('Exception: ', '');
                    });
                  }
                },
              ),
              if (errorText != null) ...[
                const SizedBox(height: 8),
                Text(errorText!, style: const TextStyle(color: DughryColors.crimsonRed)),
              ],
              const SizedBox(height: 8),
              TextButton(
                onPressed: isLoading ? null : () => Navigator.pop(dialogContext, 'preview'),
                child: const Text('فتح معاينة محلية فقط (بدون صلاحيات الخادم)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isLoading ? null : () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: isLoading ? null : () async {
                setDialogState(() { isLoading = true; errorText = null; });
                try {
                  await DughryPortalStore.signInAdmin(
                    email: emailController.text,
                    password: passwordController.text,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext, 'admin');
                } catch (error) {
                  setDialogState(() {
                    isLoading = false;
                    errorText = error.toString().replaceFirst('Exception: ', '');
                  });
                }
              },
              child: isLoading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('دخول آمن'),
            ),
          ],
        ),
      ),
    );
    emailController.dispose();
    passwordController.dispose();
    if (result == 'preview') {
      DughryPortalStore.signInAdminPreview('1234');
    }
    if ((result == 'admin' || result == 'preview') && mounted) {
      setState(() {
        _activeRole = UserRoleType.admin;
        _bottomNavIndex = 4;
      });
    }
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
          onAddToCart: (prod) async {
            await DughryAppStateStore.addToCart(prod);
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
        if (_selectedCategoryFilterId == 'open_market') {
          return const DughryMarketplaceTabView();
        }
        if (_selectedCategoryFilterId == 'transport') {
          return TransportBookingTabView(
            driverMode: _activeRole == UserRoleType.transportProvider,
            onClear: () => setState(() => _selectedCategoryFilterId = null),
          );
        }
        if (_selectedCategoryFilterId != null) {
          return _CatalogResultsTabView(
            categoryId: _selectedCategoryFilterId!,
            onClear: () => setState(() => _selectedCategoryFilterId = null),
            onAddToCart: (product) async {
              await DughryAppStateStore.addToCart(product);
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
          onRefresh: () {
            setState(() {});
            if (DughryCustomerAuthStore.isSignedIn) {
              unawaited(_refreshCustomerOrdersForBadge());
            }
          },
        );
    }
  }

  Widget _buildBottomNavItem(
    int index,
    IconData icon,
    String label, {
    bool showCartBadge = false,
    bool showOrdersBadge = false,
  }) {
    final selected = _bottomNavIndex == index;
    final iconColor = selected ? DughryColors.goldBright : Colors.white70;
    Widget iconWidget = Icon(icon, color: iconColor, size: 23);
    if (showCartBadge) {
      iconWidget = Badge(
        isLabelVisible: DughryAppStateStore.totalCartCount > 0,
        label: Text('${DughryAppStateStore.totalCartCount}'),
        child: iconWidget,
      );
    } else if (showOrdersBadge) {
      final pendingOrders = DughryAppStateStore.pendingCustomerOrderCount;
      iconWidget = Badge(
        isLabelVisible: pendingOrders > 0,
        label: Text('$pendingOrders'),
        backgroundColor: DughryColors.goldBright,
        textColor: DughryColors.royalNavyDeep,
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
              if (index == 3 && DughryCustomerAuthStore.isSignedIn) {
                unawaited(_refreshCustomerOrdersForBadge());
              }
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
    return Theme(
      data: _bottomNavIndex == 0 ? DughryColors.originalTheme : DughryColors.unifiedPageTheme,
      child: Scaffold(
      appBar: AppBar(
        backgroundColor: _bottomNavIndex == 0 ? DughryColors.royalNavyDeep : DughryColors.skyBackground,
        foregroundColor: _bottomNavIndex == 0 ? DughryColors.silverBright : DughryColors.inkText,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(
            Icons.arrow_forward_rounded,
            color: _bottomNavIndex == 0 ? DughryColors.silverBright : DughryColors.inkText,
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'دوجري | ${_activeRole.labelAr}',
              style: TextStyle(
                color: _bottomNavIndex == 0 ? DughryColors.textLight : DughryColors.inkText,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${gov.nameAr} - ${DughryLocationStore.selectedCenter}',
              style: TextStyle(
                color: _bottomNavIndex == 0 ? DughryColors.silverBright : DughryColors.royalNavyMid,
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
                backgroundColor: _bottomNavIndex == 0 ? DughryColors.royalNavyMid : DughryColors.skyBackground,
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
            icon: Icon(
              Icons.location_on_rounded,
              color: _bottomNavIndex == 0 ? DughryColors.silverPrimary : DughryColors.inkText,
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
              onPressed: _showAdminLoginDialog,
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
          decoration: BoxDecoration(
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
              _buildBottomNavItem(3, Icons.receipt_long_rounded, 'طلباتي', showOrdersBadge: true),
              _buildBottomNavItem(4, Icons.person_outline_rounded, 'حسابي'),
            ],
          ),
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
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }


  String _normalizeSearch(String value) {
    return value.toLowerCase()
        .replaceAll(RegExp(r'[ًٌٍَُِّْـ]'), '')
        .replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي').replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  Widget _buildSearchResults() {
    final query = _normalizeSearch(_searchQuery);
    final products = DughryAppStateStore.catalogProducts.where((p) =>
      _normalizeSearch('${p.nameAr} ${p.categoryTitleAr} ${p.governorateAr}').contains(query)).toList();
    final categories = DughryAppStateStore.categories.where((c) =>
      DughryAppStateStore.isCategoryVisible(c.id) &&
      _normalizeSearch('${c.titleAr} ${c.groupType}').contains(query)).toList();
    final listings = DughryMarketplaceStore.listings.where((item) =>
      item.status == MarketListingStatus.approved &&
      _normalizeSearch('${item.title} ${item.description} ${item.category} ${item.governorateAr}').contains(query)).toList();
    final providers = DughryPortalStore.publicProviders.where((r) =>
      _normalizeSearch('${r.fullName} ${r.role.labelAr} ${r.primaryDetail} ${r.governorateAr} ${r.addressOrCenter}').contains(query)).toList();

    final results = <Widget>[];
    for (final category in categories) {
      results.add(Card(
        color: DughryColors.royalNavyCard,
        elevation: 7,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: DughryColors.goldMuted.withValues(alpha: 0.35))),
        child: ListTile(
          leading: Icon(category.icon, color: DughryColors.goldBright),
          title: Text(category.titleAr, style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
          subtitle: Text('قسم • ${category.groupType}', style: const TextStyle(color: DughryColors.textSecondary)),
          trailing: const Icon(Icons.arrow_forward_ios_rounded, color: DughryColors.goldBright, size: 16),
          onTap: () => widget.onSelectCategory(category.id),
        ),
      ));
    }
    for (final product in products) {
      results.add(Card(
        color: DughryColors.royalNavyCard,
        elevation: 7,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: DughryColors.goldMuted.withValues(alpha: 0.35))),
        child: ListTile(
          leading: CircleAvatar(backgroundColor: DughryColors.royalNavySurface, child: Icon(product.icon, color: DughryColors.goldBright)),
          title: Text(product.nameAr, style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
          subtitle: Text('${product.categoryTitleAr} • ${product.governorateAr} • ${product.price.toStringAsFixed(0)} ج.م', style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 11)),
          trailing: IconButton(
            tooltip: 'إضافة إلى السلة',
            icon: const Icon(Icons.add_shopping_cart_rounded, color: DughryColors.goldBright),
            onPressed: () => widget.onAddToCart(product),
          ),
          onTap: () => widget.onSelectCategory(product.categoryId),
        ),
      ));
    }
    for (final item in listings) {
      results.add(Card(
        color: DughryColors.royalNavyCard,
        elevation: 7,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: DughryColors.goldMuted.withValues(alpha: 0.35))),
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.storefront_rounded)),
          title: Text(item.title, style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
          subtitle: Text('السوق المفتوح • ${item.category} • ${item.governorateAr} • ${item.price.toStringAsFixed(0)} ج.م', style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
          onTap: () => widget.onSelectCategory('open_market'),
        ),
      ));
    }
    for (final provider in providers) {
      results.add(Card(
        color: DughryColors.royalNavyCard,
        elevation: 7,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: DughryColors.goldMuted.withValues(alpha: 0.35))),
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.person_pin_circle_rounded)),
          title: Text(provider.fullName, style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
          subtitle: Text('${provider.role.labelAr} • ${provider.primaryDetail} • ${provider.governorateAr}', style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
        ),
      ));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
      children: [
        Row(children: [
          const Icon(Icons.search_rounded, color: DughryColors.goldBright),
          const SizedBox(width: 8),
          Expanded(child: Text('نتائج البحث عن: $_searchQuery', style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w900))),
          Text('${results.length}', style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 10),
        if (results.isEmpty)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Column(children: [
              Icon(Icons.search_off_rounded, color: DughryColors.goldBright, size: 42),
              SizedBox(height: 10),
              Text('لا توجد نتائج مطابقة حالياً', style: TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text('جرّب كلمة أخرى أو اكتب جزءاً من اسم المنتج أو الخدمة أو القسم.', textAlign: TextAlign.center, style: TextStyle(color: DughryColors.textSecondary, fontSize: 12)),
            ]),
          )
        else ...results,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_searchQuery.trim().isNotEmpty) return _buildSearchResults();
    final areaAvailable = DughryLocationStore.isCurrentAreaAvailable;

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
                      colors: [Color(0xFF123B32), Color(0xFF1B5144)],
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
                      child: FutureBuilder<String?>(
                        future: DughryCustomerAuthStore.profileImageUrl(),
                        builder: (context, snapshot) {
                          final imageUrl = snapshot.data;
                          return CircleAvatar(
                            backgroundColor: DughryColors.royalNavyDeep,
                            backgroundImage: imageUrl == null
                                ? null
                                : NetworkImage(imageUrl),
                            child: imageUrl == null
                                ? const Icon(
                                    Icons.person_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  )
                                : null,
                          );
                        },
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
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DughryNotificationsScreen(),
                      ),
                    ),
                    child: ValueListenableBuilder<List<DughryNotificationRecord>>(
                      valueListenable: DughryNotificationStore.items,
                      builder: (context, notifications, _) {
                        final unread = notifications.where((item) => !item.isRead).length;
                        return SizedBox(
                          width: 40,
                          height: 40,
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              const Icon(
                                Icons.notifications_active_rounded,
                                color: DughryColors.goldBright,
                                size: 23,
                              ),
                              if (unread > 0)
                                Positioned(
                                  top: -2,
                                  right: -4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                    decoration: const BoxDecoration(
                                      color: DughryColors.crimsonRed,
                                      borderRadius: BorderRadius.all(Radius.circular(9)),
                                    ),
                                    child: Text(
                                      unread > 99 ? '99+' : '$unread',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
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
              hintStyle: const TextStyle(color: Color(0xFF6B6658), fontSize: 13),
              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF1B3029)),
              suffixIcon: _searchQuery.isEmpty
                  ? const Icon(Icons.tune_rounded, color: Color(0xFF1B3029), size: 20)
                  : IconButton(
                      tooltip: 'مسح البحث',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF1B3029)),
                    ),
              filled: true,
              fillColor: const Color(0xFFFFFDF7),
              contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: Color(0xFFB99A62), width: 1.5),
              ),
            ),
            style: const TextStyle(color: Color(0xFF1B3029), fontSize: 14),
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
              'supermarkets',
              'open_market',
              'lawyers',
            ];
            final homeCategories = homeOrder
                .map((id) => DughryAppStateStore.categories.where((category) => category.id == id))
                .where((matches) => matches.isNotEmpty)
                .map((matches) => matches.first)
                .where((category) => DughryAppStateStore.isCategoryVisible(category.id))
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
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Colors.white, DughryColors.beigeSurface, DughryColors.beigeRaised],
                      ),
                      borderRadius: BorderRadius.circular(19),
                      border: Border.all(
                        color: isSelected ? DughryColors.goldPrimary : DughryColors.goldMuted.withValues(alpha: 0.38),
                        width: isSelected ? 1.6 : 1.0,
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
                                  color: DughryColors.inkText,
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



class _ProviderCatalogPage extends StatefulWidget {
  final ProviderDirectoryRecord provider;
  final String categoryId;
  final Future<void> Function(DughryCatalogProduct) onAddToCart;

  const _ProviderCatalogPage({
    required this.provider,
    required this.categoryId,
    required this.onAddToCart,
  });

  @override
  State<_ProviderCatalogPage> createState() => _ProviderCatalogPageState();
}

class _ProviderCatalogPageState extends State<_ProviderCatalogPage> {
  bool _loading = true;
  String? _error;
  List<DughryCatalogProduct> _items = [];

  @override
  void initState() {
    super.initState();
    _loadMenu();
  }

  Future<void> _loadMenu() async {
    if (mounted) setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await DughryAppStateStore.loadProviderCatalog(
        widget.provider,
        widget.categoryId,
      );
      if (mounted) setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() {
        _error = 'تعذر تحميل المنتجات حاليًا. تحقق من الاتصال وحاول مرة أخرى.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DughryColors.skyBackground,
      appBar: AppBar(
        backgroundColor: DughryColors.skyBackground,
        foregroundColor: DughryColors.goldBright,
        elevation: 5,
        shadowColor: Colors.black26,
        title: Text(widget.provider.fullName,
            style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.provider.primaryDetail,
                      style: const TextStyle(color: DughryColors.royalNavyMid)),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.provider.governorateAr} • ${widget.provider.addressOrCenter}',
                    style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 11),
                  ),
                  const SizedBox(height: 12),
                  const Text('المنتجات والخدمات المقدمة',
                      style: TextStyle(color: DughryColors.goldBright, fontSize: 17, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_rounded,
                            color: DughryColors.goldBright, size: 34),
                        const SizedBox(height: 10),
                        Text(_error!, textAlign: TextAlign.center,
                            style: const TextStyle(color: DughryColors.inkText)),
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: _loadMenu,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (_items.isEmpty)
              const Expanded(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'لا توجد منتجات أو خدمات منشورة لهذا النشاط في هذا القسم حتى الآن.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: DughryColors.inkText, height: 1.6),
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 9),
                  itemBuilder: (context, index) {
                    final product = _items[index];
                    return Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Colors.white, DughryColors.beigeSurface],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: DughryColors.goldMuted.withValues(alpha: 0.34)),
                        boxShadow: const [
                          BoxShadow(color: Color(0x1F172A42), blurRadius: 13, offset: Offset(0, 6)),
                          BoxShadow(color: Colors.white, blurRadius: 2, offset: Offset(-1, -1)),
                        ],
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SizedBox(
                              width: 76,
                              height: 76,
                              child: product.imageUrl == null || product.imageUrl!.isEmpty
                                  ? const ColoredBox(
                                      color: DughryColors.beigeRaised,
                                      child: Icon(Icons.shopping_bag_rounded, color: DughryColors.goldBright, size: 32),
                                    )
                                  : Image.network(
                                      product.imageUrl!,
                                      fit: BoxFit.cover,
                                      // Decode thumbnails near their display size
                                      // instead of retaining full-resolution photos.
                                      cacheWidth: 240,
                                      cacheHeight: 240,
                                      errorBuilder: (_, __, ___) => const ColoredBox(
                                        color: DughryColors.beigeRaised,
                                        child: Icon(Icons.broken_image_outlined, color: DughryColors.goldBright),
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(product.nameAr,
                                    style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
                                if (product.description.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(product.description, maxLines: 2, overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 11)),
                                ],
                                const SizedBox(height: 5),
                                Text('${product.price.toStringAsFixed(2)} ج.م ${product.unitLabel}',
                                    style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w800)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            tooltip: 'أضف للسلة',
                            onPressed: () async {
                              try {
                                await widget.onAddToCart(product);
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('تمت إضافة ${product.nameAr} إلى السلة.')),
                                );
                              } catch (_) {
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('تعذر حفظ المنتج في السلة. تحقق من الاتصال وحاول مرة أخرى.')),
                                );
                              }
                            },
                            icon: const Icon(Icons.add_shopping_cart_rounded),
                          ),
                        ],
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
}

class _CatalogResultsTabView extends StatefulWidget {
  final String categoryId;
  final VoidCallback onClear;
  final Future<void> Function(DughryCatalogProduct) onAddToCart;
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
  String? _center;
  List<ProviderDirectoryRecord> _categoryProviders = [];
  bool _loadingProviders = true;
  String? _providerLoadError;

  // Normalize Arabic location labels before matching server records. This
  // prevents invisible spaces, diacritics, and common Arabic letter variants
  // from hiding an otherwise active provider or catalog item.
  String _normalizeAreaLabel(String value) =>
      DughryLocationStore.normalizeAreaLabel(value);

  @override
  void initState() {
    super.initState();
    _loadPublicProviders();
  }

  Future<void> _loadPublicProviders({String? governorateId}) async {
    final selectedId = governorateId ??
        _governorateId ??
        DughryLocationStore.selectedGovernorateId;
    final gov = DughryLocationStore.governorates.firstWhere(
      (g) => g.id == selectedId,
      orElse: () => DughryLocationStore.currentGovernorate,
    );
    if (mounted) {
      setState(() {
        _loadingProviders = true;
        _providerLoadError = null;
      });
    }
    try {
      final loaded = await DughryPortalStore.loadPublicProvidersForCategory(
        categoryId: widget.categoryId,
        governorateAr: gov.nameAr,
        limit: 100,
      );
      if (!mounted) return;
      setState(() {
        _categoryProviders = loaded;
        _loadingProviders = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _providerLoadError = error.toString();
        _loadingProviders = false;
      });
    }
  }

  Future<void> _openProviderMenu(
    BuildContext context,
    ProviderDirectoryRecord provider,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _ProviderCatalogPage(
          provider: provider,
          categoryId: widget.categoryId,
          onAddToCart: widget.onAddToCart,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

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
    final availableCenters = DughryLocationStore.areasForGovernorate(gov.id);
    final center = _center ??
        (gov.id == DughryLocationStore.selectedGovernorateId
            ? DughryLocationStore.selectedCenter
            : (availableCenters.isNotEmpty ? availableCenters.first : ''));
    final normalizedGovernorate = _normalizeAreaLabel(gov.nameAr);
    final normalizedCenter = _normalizeAreaLabel(center);
    // Product catalogues are loaded only after a customer opens a provider.
    // Keep category discovery limited to the selected category/governorate.
    final products = <DughryCatalogProduct>[];
    final providers = _categoryProviders.where((provider) =>
      _normalizeAreaLabel(provider.governorateAr) == normalizedGovernorate &&
      _normalizeAreaLabel(DughryLocationStore.canonicalServiceCityLabel(provider.addressOrCenter)) == normalizedCenter).toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        IconButton(onPressed: widget.onClear, icon: const Icon(Icons.arrow_forward_rounded, color: DughryColors.goldBright)),
        Expanded(child: Text(category.titleAr, style: const TextStyle(color: DughryColors.goldBright, fontSize: 20, fontWeight: FontWeight.w900))),
      ]),
      DropdownButtonFormField<String>(
        value: _governorateId ?? DughryLocationStore.selectedGovernorateId,
        dropdownColor: DughryColors.beigeSurface,
        decoration: const InputDecoration(labelText: 'المحافظة', border: OutlineInputBorder()),
        items: DughryLocationStore.governorates.map((g) => DropdownMenuItem(value: g.id, child: Text(g.nameAr))).toList(),
        onChanged: (v) {
          setState(() {
            _governorateId = v;
            _center = null;
          });
          if (v != null) _loadPublicProviders(governorateId: v);
        },
      ),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        value: availableCenters.contains(center) ? center : null,
        dropdownColor: DughryColors.beigeSurface,
        decoration: const InputDecoration(labelText: 'المركز / المنطقة', border: OutlineInputBorder()),
        items: availableCenters.map((area) => DropdownMenuItem(value: area, child: Text(area))).toList(),
        onChanged: (v) => setState(() => _center = v),
      ),
      const SizedBox(height: 12),
      Text('النتائج في ${gov.nameAr} — $center', style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
      const SizedBox(height: 12),
      if (!_loadingProviders && providers.isEmpty) Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: DughryColors.beigeSurface, borderRadius: BorderRadius.circular(18), border: Border.all(color: DughryColors.goldMuted)),
        child: const Column(children: [
          Icon(Icons.search_off_rounded, color: DughryColors.goldBright, size: 36),
          SizedBox(height: 10),
          Text('لا توجد نتائج مسجلة في هذه المنطقة حالياً', textAlign: TextAlign.center, style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.bold)),
          SizedBox(height: 5),
          Text('يمكنك تغيير المحافظة أو الرجوع لاختيار قسم آخر.', textAlign: TextAlign.center, style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
        ]),
      ),
      if (_loadingProviders) const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator())),
      if (_providerLoadError != null && !_loadingProviders) Padding(padding: const EdgeInsets.all(16), child: Text('تعذر تحميل مقدمي الخدمة. حاول مرة أخرى.', style: const TextStyle(color: DughryColors.inkText))),
      if (providers.isNotEmpty) ...[
        const Padding(padding: EdgeInsets.only(bottom: 9), child: Text('مقدمو الخدمات المعتمدون', style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 15))),
        GridView.builder(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: providers.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 11, mainAxisSpacing: 12, childAspectRatio: 0.64),
          itemBuilder: (context, index) {
            final provider = providers[index];
            final providerProducts = products.where((product) => product.providerId == provider.id).toList();
            final providerIcon = provider.role == UserRoleType.doctor
                ? Icons.medical_services_rounded
                : provider.role == UserRoleType.technician
                    ? Icons.handyman_rounded
                    : provider.role == UserRoleType.hotelOwner
                        ? Icons.hotel_rounded
                        : provider.role == UserRoleType.restaurantOwner
                            ? Icons.restaurant_rounded
                            : Icons.storefront_rounded;
            return Material(
              color: DughryColors.beigeSurface,
              borderRadius: BorderRadius.circular(19),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () async {
                  if (provider.role.isProvider) {
                    await _openProviderMenu(context, provider);
                    if (mounted) setState(() {});
                  } else {
                    showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
                      backgroundColor: DughryColors.beigeSurface,
                      title: Text(provider.fullName),
                      content: Text('${provider.role.labelAr}\n${provider.primaryDetail}\n${provider.governorateAr} • ${provider.addressOrCenter}'),
                      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق'))],
                    ));
                  }
                },
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(flex: 5, child: Container(
                    margin: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(colors: [Color(0xFF245E50), DughryColors.royalNavySurface]),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: provider.profileImagePath != null && provider.profileImagePath!.trim().isNotEmpty
                        ? Image.network(
                            dughrySupabase.storage.from('provider-profiles').getPublicUrl(provider.profileImagePath!),
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Center(child: Icon(providerIcon, size: 62, color: DughryColors.goldBright)),
                          )
                        : Center(child: Icon(providerIcon, size: 62, color: DughryColors.goldBright)),
                  )),
                  Expanded(flex: 5, child: Padding(padding: const EdgeInsets.fromLTRB(9, 2, 9, 9), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(provider.fullName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900, fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(provider.primaryDetail, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                    const Spacer(),
                    Text('${provider.role.labelAr} • ${provider.governorateAr}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: DughryColors.goldBright, fontSize: 10, fontWeight: FontWeight.bold)),
                    Text(provider.addressOrCenter, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
                    if (provider.role.isProvider) ...[
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 34,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: DughryColors.goldBright,
                            foregroundColor: DughryColors.royalNavyDeep,
                            padding: const EdgeInsets.symmetric(horizontal: 7),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () async {
                            await _openProviderMenu(context, provider);
                            if (mounted) setState(() {});
                          },
                          icon: const Icon(Icons.shopping_cart_checkout_rounded, size: 15),
                          label: Text(
                            widget.categoryId == 'restaurants'
                                ? 'عرض المنيو والشراء'
                                : widget.categoryId == 'hotels'
                                    ? 'عرض الخدمات والحجز'
                                    : widget.categoryId == 'transport'
                                        ? 'اطلب الخدمة'
                                        : (widget.categoryId == 'doctor_booking' || widget.categoryId == 'technicians' || widget.categoryId == 'lawyers')
                                            ? 'عرض الخدمات والأسعار'
                                            : widget.categoryId == 'open_market'
                                            ? 'عرض المنتج'
                                            : 'عرض المنتجات',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ],
                  ]))),
                ]),
              ),
            );
          },
        ),
      ],
      if (false && products.isNotEmpty) GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: products.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 11,
          mainAxisSpacing: 12,
          childAspectRatio: 0.70,
        ),
        itemBuilder: (context, index) {
          final p = products[index];
          return Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF245E50), DughryColors.royalNavyCard, Color(0xFF123B32)],
              ),
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: DughryColors.silverPrimary.withValues(alpha: 0.42)),
              boxShadow: const [
                BoxShadow(color: Color(0x44000000), blurRadius: 11, offset: Offset(0, 5)),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 6,
                  child: Container(
                    margin: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [
                          category.accentColor.withValues(alpha: 0.36),
                          DughryColors.royalNavySurface,
                        ],
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.32),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(p.badge, style: const TextStyle(
                              color: DughryColors.inkText, fontSize: 8, fontWeight: FontWeight.w700)),
                          ),
                        ),
                        Center(
                          child: _DughryFloatingCategoryImage(
                            categoryId: p.categoryId,
                            size: 108,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(9, 2, 9, 9),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          p.nameAr,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: DughryColors.inkText,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${p.categoryTitleAr} • ${p.governorateAr}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: DughryColors.inkText, fontSize: 9),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${p.price.toStringAsFixed(0)} ج.م',
                                maxLines: 1,
                                style: const TextStyle(
                                  color: DughryColors.goldBright,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Material(
                              color: DughryColors.silverPrimary,
                              borderRadius: BorderRadius.circular(11),
                              child: InkWell(
                                onTap: () => widget.onAddToCart(p),
                                borderRadius: BorderRadius.circular(11),
                                child: const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Icon(Icons.add_shopping_cart_rounded,
                                      color: DughryColors.inkText, size: 18),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(p.unitLabel, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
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
    Color(0xFF1B5144),
    Color(0xFF2E6B5A),
    Color(0xFF45675B),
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
        .where((category) => DughryAppStateStore.isCategoryVisible(category.id))
        .toList();
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 22),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 16,
        childAspectRatio: 0.76,
      ),
      itemCount: visibleCategories.length,
      itemBuilder: (_, index) {
        final cat = visibleCategories[index];
        final isSelected = selectedCategoryId == cat.id;
        final glow = cat.accentColor.withValues(alpha: isSelected ? 0.34 : 0.22);
        return InkWell(
          onTap: () => onPickCategory(cat.id),
          borderRadius: BorderRadius.circular(23),
          child: Stack(
            children: [
              Positioned(
                left: 5,
                right: 5,
                top: 9,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: DughryColors.beigeRaised,
                    borderRadius: BorderRadius.circular(23),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.34),
                        blurRadius: 15,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: 8,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white,
                        DughryColors.beigeSurface,
                        DughryColors.beigeRaised,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(23),
                    border: Border.all(
                      color: isSelected
                          ? DughryColors.goldPrimary
                          : DughryColors.goldMuted.withValues(alpha: 0.48),
                      width: isSelected ? 1.8 : 1.1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: glow,
                        blurRadius: isSelected ? 18 : 12,
                        spreadRadius: isSelected ? 1 : 0,
                        offset: const Offset(0, 2),
                      ),
                      const BoxShadow(
                        color: Color(0x55000000),
                        blurRadius: 8,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 102,
                            height: 102,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  cat.accentColor.withValues(alpha: 0.48),
                                  cat.accentColor.withValues(alpha: 0.04),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: cat.accentColor.withValues(alpha: 0.28),
                                  blurRadius: 22,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                          ),
                          _DughryFloatingCategoryImage(
                            categoryId: cat.id,
                            size: 96,
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Text(
                        cat.titleAr,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: DughryColors.inkText,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          shadows: [
                            Shadow(color: Colors.white70, blurRadius: 2, offset: Offset(0, -1)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        cat.groupType,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: DughryColors.royalNavyMid,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (isSelected) ...[
                        const SizedBox(height: 5),
                        const Icon(Icons.check_circle_rounded,
                            color: DughryColors.goldMuted, size: 16),
                      ],
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 9,
                right: 9,
                child: Container(
                  width: 27,
                  height: 27,
                  decoration: BoxDecoration(
                    color: DughryColors.beigeRaised,
                    shape: BoxShape.circle,
                    border: Border.all(color: DughryColors.beigeRaised),
                  ),
                  child: Icon(cat.icon, size: 14, color: DughryColors.royalNavyMid),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _professionalServiceModeLabel(String mode) {
  switch (mode) {
    case 'clinic': return 'في العيادة';
    case 'home_visit': return 'زيارة منزلية';
    case 'online': return 'أونلاين';
    case 'workshop': return 'في مقر الفني';
    case 'office': return 'في مكتب المحامي';
    case 'phone': return 'استشارة هاتفية';
    default: return 'طريقة الخدمة غير محددة';
  }
}

Future<bool> _ensureCustomerReadyForCheckout(BuildContext context) async {
  if (DughryCustomerAuthStore.isSignedIn &&
      DughryCustomerAuthStore.profile != null) {
    return true;
  }
  final name = TextEditingController(
    text: DughryCustomerAuthStore.profile?['full_name'] as String? ?? '',
  );
  final phone = TextEditingController(
    text: DughryCustomerAuthStore.profile?['phone'] as String? ?? '',
  );
  final country = TextEditingController(
    text: DughryCustomerAuthStore.profile?['country_ar'] as String? ?? 'مصر',
  );
  final workplace = TextEditingController(
    text: DughryCustomerAuthStore.profile?['workplace_text'] as String? ?? '',
  );
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: DughryColors.beigeSurface,
      title: const Text('بيانات التوصيل',
          style: TextStyle(color: DughryColors.inkText)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'مرة واحدة فقط: اكتب اسمك ورقم هاتف للتواصل. لا نطلب بريدًا إلكترونيًا أو كلمة مرور.',
            style: TextStyle(color: DughryColors.inkText, fontSize: 12),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: name,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'اسم العميل'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'رقم الهاتف'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: country,
            decoration: const InputDecoration(labelText: 'بلد الإقامة'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: workplace,
            decoration: const InputDecoration(labelText: 'اسم القرية / مكان العمل أو العنوان التفصيلي (اختياري)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('لاحقًا'),
        ),
        FilledButton(
          onPressed: () {
            if (name.text.trim().isEmpty || phone.text.trim().isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('اكتب الاسم ورقم الهاتف لإتمام الطلب.'),
              ));
              return;
            }
            Navigator.pop(dialogContext, true);
          },
          child: const Text('متابعة كضيف'),
        ),
      ],
    ),
  );
  if (confirmed == true) {
    try {
      await DughryCustomerAuthStore.createOrUpdateAccount(
        fullName: name.text,
        phone: phone.text,
        governorate: DughryLocationStore.currentGovernorate.nameAr,
        center: DughryLocationStore.selectedCenter,
        country: country.text,
        workplace: workplace.text,
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('تعذر تجهيز حساب العميل: $error'),
        ));
      }
      name.dispose();
      phone.dispose();
      country.dispose();
      workplace.dispose();
      return false;
    }
  }
  name.dispose();
  phone.dispose();
  country.dispose();
  workplace.dispose();
  return confirmed == true;
}


Future<Map<String, dynamic>?> _collectProfessionalServiceSchedule(
  BuildContext context,
  Set<String> categories,
) async {
  final now = DateTime.now();
  DateTime selectedDate = DateTime(now.year, now.month, now.day + 1);
  TimeOfDay selectedTime = const TimeOfDay(hour: 10, minute: 0);
  final modes = <String, String>{
    for (final category in categories)
      category: category == 'doctor_booking'
          ? 'clinic'
          : category == 'technicians'
              ? 'home_visit'
              : 'office',
  };
  final notes = TextEditingController();
  final result = await showDialog<Map<String, dynamic>>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) {
        String dateLabel(DateTime value) =>
            '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
        String timeLabel(TimeOfDay value) =>
            '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
        List<DropdownMenuItem<String>> choices(String category) {
          final values = category == 'doctor_booking'
              ? const [('clinic','في العيادة'),('home_visit','زيارة منزلية'),('online','استشارة أونلاين')]
              : category == 'technicians'
                  ? const [('home_visit','زيارة منزلية'),('workshop','في مقر الفني')]
                  : const [('office','في مكتب المحامي'),('online','استشارة أونلاين'),('phone','استشارة هاتفية')];
          return values.map((v) => DropdownMenuItem<String>(
            value: v.$1, child: Text(v.$2, style: const TextStyle(color: DughryColors.inkText)),
          )).toList();
        }
        String categoryTitle(String id) {
          final matches = DughryAppStateStore.categories
              .where((item) => item.id == id).toList();
          return matches.isEmpty ? id : matches.first.titleAr;
        }
        return AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: const Text('تحديد موعد الخدمة', style: TextStyle(color: DughryColors.inkText)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('حدد الموعد المطلوب. الموعد يُرسل لمقدم الخدمة لتأكيد التوفر، وليس تأكيدًا فوريًا للحجز.',
                style: TextStyle(color: DughryColors.royalNavyMid, fontSize: 12)),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: dialogContext,
                    initialDate: selectedDate,
                    firstDate: DateTime(now.year, now.month, now.day),
                    lastDate: now.add(const Duration(days: 90)),
                  );
                  if (picked != null) setDialogState(() => selectedDate = picked);
                },
                icon: const Icon(Icons.calendar_month),
                label: Text('التاريخ: ${dateLabel(selectedDate)}'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showTimePicker(context: dialogContext, initialTime: selectedTime);
                  if (picked != null) setDialogState(() => selectedTime = picked);
                },
                icon: const Icon(Icons.access_time),
                label: Text('الساعة: ${timeLabel(selectedTime)}'),
              ),
              const SizedBox(height: 8),
              ...categories.map((category) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DropdownButtonFormField<String>(
                  value: modes[category],
                  decoration: InputDecoration(labelText: 'طريقة الخدمة — ${categoryTitle(category)}'),
                  items: choices(category),
                  onChanged: (value) {
                    if (value != null) setDialogState(() => modes[category] = value);
                  },
                ),
              )),
              TextField(
                controller: notes,
                maxLines: 2,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات لمقدم الخدمة (اختياري)',
                  hintText: 'اكتب تفاصيل تساعد مقدم الخدمة',
                ),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                final scheduled = DateTime(
                  selectedDate.year, selectedDate.month, selectedDate.day,
                  selectedTime.hour, selectedTime.minute,
                );
                if (!scheduled.isAfter(DateTime.now().add(const Duration(minutes: 15))) ||
                    scheduled.isAfter(DateTime.now().add(const Duration(days: 90)))) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('اختر موعدًا بعد 15 دقيقة وخلال 90 يومًا.'),
                  ));
                  return;
                }
                Navigator.pop(dialogContext, {
                  'scheduledAt': scheduled,
                  'modes': Map<String, String>.from(modes),
                  'notes': notes.text.trim(),
                });
              },
              child: const Text('حفظ الموعد والمتابعة'),
            ),
          ],
        );
      },
    ),
  );
  notes.dispose();
  return result;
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
                  color: DughryColors.inkText,
                  size: 45,
                ),
              ),
              const SizedBox(height: 17),
              const Text(
                'سلتك لسه فاضية',
                style: TextStyle(
                  color: DughryColors.inkText,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'اختار المنتجات والخدمات اللي محتاجها من أقسام دوجري، وهتلاقيها هنا.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: DughryColors.inkText,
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
                      Color(0xFF245E50),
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
                        color: DughryColors.inkText,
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
                              color: DughryColors.inkText,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${entry.lineTotal.toStringAsFixed(0)} ج.م',
                            style: const TextStyle(
                              color: DughryColors.inkText,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'الكمية: ${entry.quantity}',
                            style: const TextStyle(
                              color: DughryColors.inkText,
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
                          onPressed: () async {
                            await DughryAppStateStore.addToCart(entry.product);
                            onChanged();
                          },
                        ),
                        const SizedBox(height: 7),
                        _cartQuantityButton(
                          icon: Icons.remove_rounded,
                          color: DughryColors.crimsonRed,
                          onPressed: () async {
                            await DughryAppStateStore.decrementOrRemove(entry.product.id);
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
              colors: [Color(0xFF245E50), DughryColors.royalNavyDeep],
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
                      color: DughryColors.inkText,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${DughryAppStateStore.cartSubtotal.toStringAsFixed(0)} ج.م',
                    style: const TextStyle(
                      color: DughryColors.inkText,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () async {
                  final ready = await _ensureCustomerReadyForCheckout(context);
                  if (!ready) return;
                  final professionalEntries = items.where((entry) =>
                      DughryProfessionalServiceFlow.isProfessionalCategory(entry.product.categoryId)).toList();
                  final serviceCategories = professionalEntries
                      .map((entry) => entry.product.categoryId).toSet();
                  final professionalProviders = professionalEntries
                      .map((entry) => entry.product.providerId).whereType<String>().toSet();
                  if (serviceCategories.length > 1 || professionalProviders.length > 1) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('كل حجز مهني يتم منفصلًا: اختر طبيبًا واحدًا أو فنيًا واحدًا أو محاميًا واحدًا في كل عملية.'),
                    ));
                    return;
                  }
                  Map<String, dynamic>? serviceSchedule;
                  if (serviceCategories.isNotEmpty) {
                    serviceSchedule = await _collectProfessionalServiceSchedule(context, serviceCategories);
                    if (serviceSchedule == null) return;
                  }
                  try {
                    final created = await DughryAppStateStore.checkoutCart(
                      locationLabel, serviceSchedule: serviceSchedule);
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
                        backgroundColor: DughryColors.royalNavyMid,
                        content: Text('تم إرسال ${created.length} طلب/طلبات إلى التجار المعنيين بنجاح.'),
                      ),
                    );
                  } catch (error) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تعذر إرسال الطلب إلى الخادم؛ السلة محفوظة ويمكنك المحاولة مرة أخرى. $error'),
                      ),
                    );
                  }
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

class _OrdersTabView extends StatefulWidget {
  const _OrdersTabView();

  @override
  State<_OrdersTabView> createState() => _OrdersTabViewState();
}

class _OrdersTabViewState extends State<_OrdersTabView> {
  bool _loading = false;
  String? _error;
  Set<String> _reviewedOrderIds = {};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (!DughryCustomerAuthStore.isSignedIn) return;
    setState(() { _loading = true; _error = null; });
    try {
      await DughryAppStateStore.refreshCustomerOrders();
      final userId = DughryCustomerAuthStore.userId;
      if (userId != null) {
        final reviews = await dughrySupabase
            .from('customer_order_reviews')
            .select('order_id')
            .eq('customer_user_id', userId);
        _reviewedOrderIds = (reviews as List)
            .map((row) => (row as Map)['order_id'] as String)
            .toSet();
      }
    } catch (error) {
      _error = 'تعذر تحميل طلباتك من الخادم: $error';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmReceived(DughryOrderRecord order) async {
    try {
      await dughrySupabase.rpc(
        order.isProfessionalService
            ? 'confirm_professional_service_completion'
            : 'confirm_customer_order_received',
        params: {'p_order_id': order.orderId},
      );
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(order.isProfessionalService
              ? 'تم تأكيد إتمام الخدمة وإبلاغ مقدم الخدمة.'
              : 'تم تأكيد استلام الطلب وإبلاغ الإدارة.'),
        ));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تأكيد الإتمام: $error')),
        );
      }
    }
  }

  Future<void> _confirmPayment(DughryOrderRecord order) async {
    try {
      await dughrySupabase.rpc(
        order.isProfessionalService
            ? 'confirm_professional_service_customer_payment'
            : 'confirm_customer_order_payment',
        params: {'p_order_id': order.orderId},
      );
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(order.isProfessionalService
              ? 'تم تسجيل تأكيد دفع قيمة الخدمة. بانتظار تأكيد مقدم الخدمة.'
              : 'تم تسجيل تأكيدك للدفع. بانتظار تأكيد التاجر.'),
        ));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تأكيد الدفع: $error')),
        );
      }
    }
  }

  Future<void> _cancelProfessionalBooking(DughryOrderRecord order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إلغاء الحجز'),
        content: const Text('هل تريد إلغاء هذا الحجز؟ يمكن الإلغاء قبل بدء الخدمة فقط.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('تأكيد الإلغاء')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await dughrySupabase.rpc('cancel_professional_service_booking', params: {
        'p_order_id': order.orderId,
      });
      await _refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إلغاء الحجز وإبلاغ مقدم الخدمة.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر إلغاء الحجز: $error')),
      );
    }
  }

  Future<void> _submitReview(DughryOrderRecord order) async {
    var rating = 5;
    final comment = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: const Text('قيّم تجربتك مع التاجر', style: TextStyle(color: DughryColors.goldBright)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<int>(
              initialValue: rating,
              decoration: const InputDecoration(labelText: 'التقييم'),
              items: List.generate(5, (index) => DropdownMenuItem(value: index + 1, child: Text('${index + 1} نجوم'))),
              onChanged: (value) { if (value != null) setDialogState(() => rating = value); },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: comment,
              maxLines: 3,
              maxLength: 1000,
              decoration: const InputDecoration(labelText: 'اكتب رأيك (اختياري)', border: OutlineInputBorder()),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('إرسال التقييم')),
          ],
        ),
      ),
    );
    if (confirmed != true) { comment.dispose(); return; }
    try {
      await dughrySupabase.rpc('submit_customer_order_review', params: {
        'p_order_id': order.orderId,
        'p_rating': rating,
        'p_review_text': comment.text.trim(),
      });
      if (mounted) {
        setState(() => _reviewedOrderIds.add(order.orderId));
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('شكرًا لك، تم حفظ تقييمك.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ التقييم: $error')));
    } finally {
      comment.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = DughryAppStateStore.orders;
    if (_loading && orders.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && orders.isEmpty) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, textAlign: TextAlign.center,
            style: const TextStyle(color: DughryColors.inkText)),
          TextButton.icon(onPressed: _refresh,
            icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
        ]),
      ));
    }
    if (!DughryCustomerAuthStore.isSignedIn && orders.isEmpty) {
      return const Center(child: Padding(
        padding: EdgeInsets.all(24),
        child: Text('استخدم دوجري كضيف من حسابي أو أكمل اسمك ورقم هاتفك عند أول طلب علشان تحفظ طلباتك على جهازك.',
          textAlign: TextAlign.center,
          style: TextStyle(color: DughryColors.inkText)),
      ));
    }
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
                  color: DughryColors.inkText,
                  size: 43,
                ),
              ),
              const SizedBox(height: 17),
              const Text(
                'لسه مفيش طلبات',
                style: TextStyle(
                  color: DughryColors.inkText,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'لما تعمل أول طلب من دوجري، هتقدر تتابع تفاصيله وحالته من هنا.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: DughryColors.inkText,
                  fontSize: 12,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.builder(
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
                Color(0xFF245E50),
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
                    color: DughryColors.inkText,
                    size: 21,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'طلب #${o.orderId}',
                      style: const TextStyle(
                        color: DughryColors.inkText,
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
                        color: DughryColors.inkText,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                o.itemsSummary.isEmpty ? o.summaryText : o.itemsSummary,
                style: const TextStyle(
                  color: DughryColors.inkText,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              if (o.serviceScheduledAt != null) ...[
                const SizedBox(height: 8),
                Row(children: [
                  const Icon(Icons.event_available, color: DughryColors.goldBright, size: 17),
                  const SizedBox(width: 6),
                  Expanded(child: Text(
                    'الموعد المطلوب: ${o.serviceScheduledAt!.toLocal().toString().substring(0, 16)} • ${_professionalServiceModeLabel(o.serviceMode)}',
                    style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800),
                  )),
                ]),
                Text('حالة الحجز: ${DughryProfessionalServiceFlow.bookingStatusLabel(o.serviceBookingStatus)}',
                  style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800)),
                if (o.serviceNotes.isNotEmpty)
                  Text('ملاحظاتك: ${o.serviceNotes}', style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              ],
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
                        color: DughryColors.inkText,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  Text(
                    '${o.totalAmount.toStringAsFixed(0)} ج.م',
                    style: const TextStyle(
                      color: DughryColors.inkText,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              if (o.isProfessionalService &&
                  o.serviceBookingStatus == 'awaiting_customer_confirmation') ...[
                const SizedBox(height: 12),
                SizedBox(width: double.infinity, child: FilledButton.icon(
                  onPressed: () => _confirmReceived(o),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('تأكيد إتمام الخدمة'),
                )),
              ] else if (!o.isProfessionalService &&
                  o.deliveryStatus == 'delivered' && o.customerReceivedAt == null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _confirmReceived(o),
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: const Text('تأكيد استلام الطلب'),
                  ),
                ),
              ],
              if (o.isProfessionalService &&
                  {'pending_provider','confirmed'}.contains(o.serviceBookingStatus)) ...[
                const SizedBox(height: 6),
                SizedBox(width: double.infinity, child: TextButton.icon(
                  onPressed: () => _cancelProfessionalBooking(o),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('إلغاء الحجز'),
                )),
              ],
              if (o.customerReceivedAt != null) ...[
                const SizedBox(height: 10),
                const Row(
                  children: [
                    Icon(Icons.verified_rounded, color: Colors.greenAccent, size: 18),
                    SizedBox(width: 6),
                    Text('تم تأكيد استلامك للطلب', style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  o.paymentStatus == 'confirmed'
                      ? 'الدفع: تم التأكيد من العميل والتاجر'
                      : o.customerPaidAt != null && o.merchantPaidAt == null
                          ? 'الدفع: أكدت الدفع — بانتظار تأكيد التاجر'
                          : o.merchantPaidAt != null && o.customerPaidAt == null
                              ? 'الدفع: التاجر أكد التحصيل — بانتظار تأكيدك'
                              : 'الدفع: لم يتم تأكيده من الطرفين بعد',
                  style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                if (o.paymentMethod == 'cash_on_delivery' &&
                    o.paymentStatus != 'confirmed' &&
                    o.customerPaidAt == null) ...[
                  const SizedBox(height: 8),
                  SizedBox(width: double.infinity, child: OutlinedButton.icon(
                    onPressed: () => _confirmPayment(o),
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('تأكيد أنني دفعت المبلغ'),
                  )),
                ],
                if (!_reviewedOrderIds.contains(o.orderId)) ...[
                  const SizedBox(height: 8),
                  SizedBox(width: double.infinity, child: OutlinedButton.icon(
                    onPressed: () => _submitReview(o),
                    icon: const Icon(Icons.star_rate_rounded),
                    label: Text(o.isProfessionalService ? 'قيّم مقدم الخدمة' : 'قيّم التاجر والطلب'),
                  )),
                ] else
                  const Padding(padding: EdgeInsets.only(top: 7), child: Text('شكرًا لك، تم تسجيل تقييمك.', style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w700))),
              ],
            ],
          ),
        );
      },
    ));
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
  UserRoleType? _approvedProviderRole;
  bool _roleWasManuallySelected = false;
  bool _showProfileEditor = false;
  bool _showActivityManager = false;
  StreamSubscription<AuthState>? _providerAuthSubscription;

  @override
  void initState() {
    super.initState();
    _formRole = UserRoleType.registrationOptions.contains(widget.activeRole)
        ? widget.activeRole
        : UserRoleType.customer;
    _restoreRegisteredProviderRole();
    _providerAuthSubscription =
        dughrySupabase.auth.onAuthStateChange.listen((_) {
      _roleWasManuallySelected = false;
      _restoreRegisteredProviderRole();
    });
  }

  @override
  void dispose() {
    _providerAuthSubscription?.cancel();
    super.dispose();
  }

  Future<void> _restoreRegisteredProviderRole() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null || DughryPortalStore.isAdminAuthenticated) {
      if (mounted) setState(() => _approvedProviderRole = null);
      return;
    }
    if (mounted) setState(() => _approvedProviderRole = null);
    try {
      final rows = await dughrySupabase
          .from('registration_requests')
          .select('id,role,provider_type,status')
          .eq('user_id', user.id)
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .limit(20);
      UserRoleType? resolvedRole;
      for (final raw in rows as List) {
        final row = Map<String, dynamic>.from(raw as Map);
        final storedRole = row['role'] as String?;
        final providerType = row['provider_type'] as String?;
        String? categoryKey;
        if (providerType == 'merchant' || storedRole == 'merchant') {
          final providerId = row['id'] as String?;
          if (providerId != null) {
            final directory = await dughrySupabase
                .from('provider_directory')
                .select('category_key')
                .eq('provider_id', providerId)
                .maybeSingle();
            categoryKey = directory?['category_key'] as String?;
          }
        }
        resolvedRole = UserRoleType.fromProviderRecord(
          providerType: providerType,
          storedRole: storedRole,
          categoryKey: categoryKey,
        );
        if (resolvedRole != null && resolvedRole != UserRoleType.merchant) {
          if (!_roleWasManuallySelected || resolvedRole == _formRole) break;
          resolvedRole = null;
        }
      }
      if (!mounted) return;
      // Always retain the approved provider role, even when the user manually
      // selects a role tab. Otherwise the provider action buttons disappear.
      final approvedForSelection = _roleWasManuallySelected
          ? (resolvedRole == _formRole ? resolvedRole : null)
          : resolvedRole;
      if (approvedForSelection == null) {
        setState(() => _approvedProviderRole = null);
        return;
      }
      setState(() {
        _approvedProviderRole = approvedForSelection;
        if (!_roleWasManuallySelected) _formRole = approvedForSelection;
      });
      if (!_roleWasManuallySelected) widget.onRoleChanged(approvedForSelection);
    } catch (error) {
      debugPrint('DUGHRY provider role restore skipped: $error');
    }
  }

  @override
  void didUpdateWidget(covariant _AccountAndAdminTabView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeRole != widget.activeRole) {
      _formRole = UserRoleType.registrationOptions.contains(widget.activeRole)
          ? widget.activeRole
          : UserRoleType.customer;
    }
  }

  Future<void> _signOutProvider() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('تسجيل الخروج', style: TextStyle(color: DughryColors.inkText)),
        content: const Text('هل تريد تسجيل الخروج من حساب مؤدي الخدمة؟',
            style: TextStyle(color: DughryColors.inkText)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await DughryPortalStore.signOutProvider();
      if (!mounted) return;
      _roleWasManuallySelected = false;
      setState(() {
        _approvedProviderRole = null;
        _formRole = UserRoleType.customer;
        _showProfileEditor = false;
        _showActivityManager = false;
      });
      widget.onRoleChanged(UserRoleType.customer);
      widget.onRefresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تسجيل الخروج: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdminMode = widget.activeRole == UserRoleType.admin;
    if (isAdminMode) {
      return _AdminPreviewPanel(
        onLogout: () async {
          await DughryPortalStore.signOutAdmin();
          if (mounted) {
            widget.onRoleChanged(UserRoleType.customer);
            setState(() => _formRole = UserRoleType.customer);
          }
        },
      );
    }

    // An admin identity must never be treated as a customer/provider identity.
    // Offer an explicit, safe switch instead of showing a misleading signup
    // form that fails later with an admin-code message.
    final adminSession = DughryPortalStore.isAdminAuthenticated;
    if (adminSession) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: DughryColors.beigeSurface,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.admin_panel_settings_rounded,
                      color: DughryColors.goldBright, size: 42),
                  const SizedBox(height: 10),
                  const Text(
                    'جلسة الإدارة مفتوحة حاليًا',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: DughryColors.inkText,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'لا يمكن استخدام حساب الإدارة كحساب عميل أو مقدم خدمة. '
                    'للانتقال إلى حسابك الشخصي، اضغط تبديل الحساب ثم أنشئ حسابك أو سجّل الدخول.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: DughryColors.inkText, height: 1.5),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'تبديل الحساب لا يحذف السلة المحلية أو الطلبات المحفوظة على الجهاز.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: DughryColors.inkText, fontSize: 11),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () async {
                      try {
                        await DughryPortalStore.signOutAdmin();
                        if (!mounted) return;
                        widget.onRoleChanged(UserRoleType.customer);
                        setState(() => _formRole = UserRoleType.customer);
                        widget.onRefresh();
                      } catch (error) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('تعذر تبديل الحساب: $error')),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.switch_account_rounded),
                    label: const Text('تبديل إلى حساب المستخدم'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                Color(0xFF245E50),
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
                      color: DughryColors.inkText,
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
                            color: DughryColors.inkText,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'اختار نوع الحساب المناسب ليك',
                          style: TextStyle(
                            color: DughryColors.inkText,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      avatar: const Icon(Icons.person_rounded, size: 18),
                      label: const Text('حساب عميل'),
                      selected: _formRole == UserRoleType.customer,
                      onSelected: (_) {
                        _roleWasManuallySelected = true;
                        widget.onRoleChanged(UserRoleType.customer);
                        setState(() => _formRole = UserRoleType.customer);
                        unawaited(_restoreRegisteredProviderRole());
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      avatar: const Icon(Icons.storefront_rounded, size: 18),
                      label: const Text('حساب مؤدي خدمة'),
                      selected: _formRole.isProvider,
                      onSelected: (_) {
                        final providers = UserRoleType.registrationOptions
                            .where((role) => role.isProvider)
                            .toList();
                        final nextRole = _formRole.isProvider
                            ? _formRole
                            : providers.first;
                        _roleWasManuallySelected = true;
                        widget.onRoleChanged(nextRole);
                        setState(() => _formRole = nextRole);
                        unawaited(_restoreRegisteredProviderRole());
                      },
                    ),
                  ),
                ],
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
              color: DughryColors.beigeSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: DughryColors.borderSubtle),
            ),
            child: const Text(
              'لوحة الإدارة محجوبة في هذه النسخة التجريبية. سيتم تفعيلها بعد ربط تسجيل دخول آمن وخادم لحفظ طلبات التجار والفنيين والأطباء.',
              style: TextStyle(color: DughryColors.inkText),
            ),
          ),
        ] else ...[
          if (_formRole.isProvider) ...[
            DropdownButtonFormField<UserRoleType>(
              initialValue: _formRole,
              dropdownColor: DughryColors.beigeSurface,
              decoration: const InputDecoration(
                labelText: 'اختار نوع الخدمة',
                filled: true,
                fillColor: DughryColors.beigeSurface,
              ),
              items: UserRoleType.registrationOptions
                  .where((role) => role.isProvider)
                  .map((role) => DropdownMenuItem(value: role, child: Text(role.labelAr)))
                  .toList(),
              onChanged: (val) {
                if (val != null) {
                  _roleWasManuallySelected = true;
                  widget.onRoleChanged(val);
                  setState(() => _formRole = val);
                  unawaited(_restoreRegisteredProviderRole());
                }
              },
            ),
            const SizedBox(height: 12),
          ],
          if (_formRole.isProvider &&
              dughrySupabase.auth.currentUser != null &&
              _approvedProviderRole == _formRole) ...[
            _MerchantOrdersPanel(role: _formRole),
            Card(
              color: _formRole == UserRoleType.transportProvider
                  ? const Color(0xFFFFFDF7)
                  : DughryColors.royalNavyCard,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'إدارة نشاطك في دوجري',
                      style: TextStyle(
                        color: _formRole == UserRoleType.transportProvider
                            ? const Color(0xFF123B32)
                            : DughryColors.goldBright,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => setState(() {
                              _showProfileEditor = !_showProfileEditor;
                              _showActivityManager = false;
                            }),
                            icon: const Icon(Icons.edit_rounded),
                            label: const Text('تعديل بياناتي'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => setState(() {
                              _showActivityManager = !_showActivityManager;
                              _showProfileEditor = false;
                            }),
                            icon: const Icon(Icons.storefront_rounded),
                            label: const Text('إدارة نشاطي'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _signOutProvider,
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('تسجيل الخروج'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _formRole == UserRoleType.transportProvider
                            ? const Color(0xFF123B32)
                            : DughryColors.goldBright,
                        side: BorderSide(
                          color: _formRole == UserRoleType.transportProvider
                              ? const Color(0xFF123B32)
                              : DughryColors.goldBright,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_showProfileEditor)
              ProviderProfileManagementPanel(
                role: _formRole,
                onChanged: () {
                  widget.onRefresh();
                  setState(() {});
                },
              ),
            if (_showActivityManager)
              _ProviderCatalogPanel(role: _formRole),
          ]
          else if (_formRole == UserRoleType.customer)
            CustomerAccountPanel(onChanged: widget.onRefresh)
          else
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

class _MerchantOrdersPanel extends StatefulWidget {
  final UserRoleType role;

  const _MerchantOrdersPanel({required this.role});

  @override
  State<_MerchantOrdersPanel> createState() => _MerchantOrdersPanelState();
}

class _MerchantOrdersPanelState extends State<_MerchantOrdersPanel> {
  String? _providerId;
  bool _loading = true;
  String? _error;
  List<DughryOrderRecord> _orders = [];
  List<Map<String, dynamic>> _financialLedger = [];
  String? _financialLedgerError;
  String _statementPeriod = 'weekly';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() { _loading = false; _providerId = null; _orders = []; });
      return;
    }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      String? providerId;
      final departmentCategory = switch (widget.role) {
        UserRoleType.restaurantOwner => 'restaurants',
        UserRoleType.supermarketOwner => 'supermarkets',
        UserRoleType.clothingShopOwner => 'clothing',
        UserRoleType.electricalApplianceShopOwner => 'electrical_appliances',
        UserRoleType.sparePartsShopOwner => 'spare_parts',
        UserRoleType.homeToolsShopOwner => 'home_tools',
        UserRoleType.doctor => 'doctor_booking',
        UserRoleType.technician => 'technicians',
        UserRoleType.lawyer => 'lawyers',
        _ => null,
      };
      if (departmentCategory != null) {
        final requests = await dughrySupabase
            .from('registration_requests')
            .select('id')
            .eq('user_id', user.id)
            .inFilter('role', ['merchant', 'doctor', 'technician'])
            .eq('status', 'active')
            .order('created_at', ascending: false)
            .limit(30);
        for (final raw in requests as List) {
          final candidateId = (raw as Map)['id'] as String;
          final directory = await dughrySupabase
              .from('provider_directory')
              .select('category_key')
              .eq('provider_id', candidateId)
              .maybeSingle();
          if (directory?['category_key'] == departmentCategory) {
            providerId = candidateId;
            break;
          }
        }
      } else {
        final request = await dughrySupabase
            .from('registration_requests')
            .select('id')
            .eq('user_id', user.id)
            .eq('role', 'merchant')
            .eq('status', 'active')
            .order('created_at', ascending: false)
            .limit(1)
            .maybeSingle();
        providerId = request?['id'] as String?;
      }
      if (providerId == null) {
        if (mounted) setState(() { _providerId = null; _orders = []; _loading = false; });
        return;
      }
      final rows = await dughrySupabase
          .from('customer_orders')
          .select('order_id,created_at,governorate_ar,summary_text,total_amount,status_text,latitude,longitude,customer_full_name,customer_phone,address_text,admin_approval_status,preparation_status,delivery_status,payment_status,payment_method,customer_paid_at,merchant_paid_at,customer_received_at,commission_rate,commission_amount,provider_confirmation_status,service_scheduled_at,service_mode,service_notes,service_booking_status,service_provider_confirmed_at,service_started_at,service_completed_at,customer_service_confirmed_at,service_cancellation_reason,customer_order_items(product_name,quantity,unit_price,category_id)')
          .eq('assigned_provider_id', providerId)
          .order('created_at', ascending: false)
          .limit(100);
      final orders = (rows as List)
          .map((raw) => DughryAppStateStore._orderFromRemote(
                Map<String, dynamic>.from(raw as Map),
              ))
          .toList();
      var financialLedger = <Map<String, dynamic>>[];
      String? financialLedgerError;
      if (departmentCategory != null) {
        try {
          // Load all ledger entries in pages for the all-time statement.
          const pageSize = 500;
          var offset = 0;
          while (true) {
            final ledgerRows = await dughrySupabase
                .from('provider_financial_ledger')
                .select('order_id,provider_name,service_summary,service_value,dughry_rate,dughry_amount,completed_at,customer_full_name')
                .eq('provider_id', providerId)
                .order('completed_at', ascending: false)
                .range(offset, offset + pageSize - 1);
            final page = (ledgerRows as List)
                .map((row) => Map<String, dynamic>.from(row as Map)).toList();
            financialLedger.addAll(page);
            if (page.length < pageSize) break;
            offset += pageSize;
          }
        } catch (error) {
          financialLedgerError = 'تعذر تحميل إجمالي عمولة دوجري: $error';
        }
      }
      if (mounted) setState(() {
        _providerId = providerId;
        _orders = orders;
        _financialLedger = financialLedger;
        _financialLedgerError = financialLedgerError;
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'تعذر تحميل طلبات النشاط: $error';
      });
    }
  }

  Future<void> _professionalAct(DughryOrderRecord order, String action) async {
    try {
      await dughrySupabase.rpc('update_professional_service_booking', params: {
        'p_order_id': order.orderId,
        'p_action': action,
      });
      await _refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تحديث حالة الحجز وإبلاغ العميل.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحديث الحجز: $error')),
      );
    }
  }

  Future<void> _act(DughryOrderRecord order, String action) async {
    try {
      await dughrySupabase.rpc('update_merchant_order_status', params: {
        'p_order_id': order.orderId,
        'p_action': action,
      });
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث حالة الطلب وإبلاغ العميل.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تحديث الطلب: $error')),
        );
      }
    }
  }

  List<Widget> _actions(DughryOrderRecord order) {
    if ({UserRoleType.doctor, UserRoleType.technician, UserRoleType.lawyer}.contains(widget.role)) {
      if (order.serviceScheduledAt == null || order.paymentStatus == 'confirmed') return [];
      final status = order.serviceBookingStatus.isEmpty ? 'pending_provider' : order.serviceBookingStatus;
      final serviceName = switch (widget.role) {
        UserRoleType.doctor => 'الكشف',
        UserRoleType.technician => 'الزيارة والخدمة',
        _ => 'الاستشارة',
      };
      if (status == 'pending_provider') {
        return [
          FilledButton(onPressed: () => _professionalAct(order, 'confirm_booking'),
            child: const Text('تأكيد الموعد')),
          OutlinedButton(onPressed: () => _professionalAct(order, 'decline_booking'),
            child: const Text('اعتذار عن الحجز')),
        ];
      }
      if (status == 'confirmed') {
        return [FilledButton(onPressed: () => _professionalAct(order, 'start_service'),
          child: Text('بدء $serviceName'))];
      }
      if (status == 'in_progress') {
        return [FilledButton(onPressed: () => _professionalAct(order, 'complete_service'),
          child: Text('تأكيد إتمام $serviceName'))];
      }
      if (status == 'customer_confirmed' &&
          order.paymentMethod == 'cash_on_delivery' &&
          order.merchantPaidAt == null) {
        return [FilledButton.icon(
          onPressed: () async {
            try {
              await dughrySupabase.rpc('confirm_professional_service_provider_payment',
                params: {'p_order_id': order.orderId});
              await _refresh();
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم تسجيل استلام المبلغ وتحديث كشف الحساب.')),
              );
            } catch (error) {
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('تعذر تأكيد استلام المبلغ: $error')),
              );
            }
          },
          icon: const Icon(Icons.payments_rounded),
          label: const Text('تأكيد استلام المبلغ'),
        )];
      }
      return [];
    }
    if (order.statusText == 'ملغي') return [];
    // Restaurant owners control acceptance/rejection; no admin approval is required.
    final canRespondToNewOrder = widget.role == UserRoleType.restaurantOwner ||
        order.adminApprovalStatus != 'approved';
    if (canRespondToNewOrder &&
        order.statusText == 'بانتظار الاستلام') {
      return [
        OutlinedButton(
          onPressed: () => _act(order, 'accept'),
          child: const Text('قبول الطلب'),
        ),
        TextButton(
          onPressed: () => _act(order, 'reject'),
          child: const Text('اعتذار عن الطلب'),
        ),
      ];
    }
    if (order.preparationStatus == 'not_started' &&
        order.statusText == 'تم الاستلام') {
      return [FilledButton(
        onPressed: () => _act(order, 'preparing'),
        child: const Text('بدء التجهيز'),
      )];
    }
    if (order.preparationStatus == 'preparing') {
      return [FilledButton(
        onPressed: () => _act(order, 'ready'),
        child: const Text('الطلب جاهز'),
      )];
    }
    if (order.preparationStatus == 'ready' &&
        order.deliveryStatus == 'not_started') {
      return [FilledButton(
        onPressed: () => _act(order, 'out_for_delivery'),
        child: const Text('خرج للتوصيل'),
      )];
    }
    if (order.deliveryStatus == 'delivered' &&
        order.customerReceivedAt != null &&
        order.paymentMethod == 'cash_on_delivery' &&
        order.merchantPaidAt == null) {
      return [FilledButton.icon(
        onPressed: () => _act(order, 'confirm_payment'),
        icon: const Icon(Icons.payments_rounded),
        label: const Text('تأكيد استلام المبلغ'),
      )];
    }
    if (order.deliveryStatus == 'out_for_delivery') {
      return [FilledButton(
        onPressed: () => _act(order, 'delivered'),
        child: const Text('تأكيد التسليم'),
      )];
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(18),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (_error != null) {
      return Card(
        child: ListTile(
          title: const Text('طلبات نشاطك'),
          subtitle: Text(_error!),
          trailing: IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ),
      );
    }
    if (_providerId == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Text(
            'طلبات نشاطك ستظهر هنا بعد اعتماد حساب مقدم الخدمة من الإدارة.',
            style: TextStyle(color: DughryColors.inkText),
          ),
        ),
      );
    }
    final isFinancialStatementProvider = {
      UserRoleType.clothingShopOwner,
      UserRoleType.restaurantOwner,
      UserRoleType.supermarketOwner,
      UserRoleType.electricalApplianceShopOwner,
      UserRoleType.sparePartsShopOwner,
      UserRoleType.homeToolsShopOwner,
      UserRoleType.doctor,
      UserRoleType.technician,
      UserRoleType.lawyer,
    }.contains(widget.role);
    final providerDepartmentLabel = switch (widget.role) {
      UserRoleType.clothingShopOwner => 'الملابس',
      UserRoleType.restaurantOwner => 'المطاعم',
      UserRoleType.supermarketOwner => 'السوبر ماركت',
      UserRoleType.electricalApplianceShopOwner => 'الأجهزة الكهربائية',
      UserRoleType.sparePartsShopOwner => 'قطع الغيار',
      UserRoleType.homeToolsShopOwner => 'الأدوات والمستلزمات المنزلية',
      UserRoleType.doctor => 'حجز الأطباء',
      UserRoleType.technician => 'خدمات الفنيين والعمال',
      UserRoleType.lawyer => 'المحاماة والاستشارات القانونية',
      _ => 'النشاط',
    };
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayRows = _financialLedger.where((row) {
      final completedAt = DateTime.tryParse(row['completed_at']?.toString() ?? '')?.toLocal();
      return completedAt != null && completedAt.year == today.year &&
          completedAt.month == today.month && completedAt.day == today.day;
    }).toList();
    final todayCommission = todayRows.fold<double>(0, (sum, row) =>
        sum + ((row['dughry_amount'] as num?)?.toDouble() ?? 0));
    final totalRecordedCommission = _financialLedger.fold<double>(0, (sum, row) =>
        sum + ((row['dughry_amount'] as num?)?.toDouble() ?? 0));
    final statementRows = _financialLedger.where((row) {
      final completedAt = DateTime.tryParse(row['completed_at']?.toString() ?? '')?.toLocal();
      if (completedAt == null) return false;
      if (_statementPeriod == 'daily') {
        return completedAt.year == today.year && completedAt.month == today.month && completedAt.day == today.day;
      }
      if (_statementPeriod == 'monthly') {
        return completedAt.year == today.year && completedAt.month == today.month;
      }
      final weekStart = today.subtract(Duration(days: today.weekday - 1));
      return !completedAt.isBefore(weekStart) && completedAt.isBefore(weekStart.add(const Duration(days: 7)));
    }).toList();
    final statementCommission = statementRows.fold<double>(0, (sum, row) =>
        sum + ((row['dughry_amount'] as num?)?.toDouble() ?? 0));
    final statementServiceValue = statementRows.fold<double>(0, (sum, row) =>
        sum + ((row['service_value'] as num?)?.toDouble() ?? 0));
    final providerNetAmount = statementServiceValue - statementCommission;
    return Card(
      color: DughryColors.beigeSurface,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('طلبات نشاطك',
                    style: TextStyle(color: DughryColors.inkText,
                      fontWeight: FontWeight.w900, fontSize: 16)),
                ),
                IconButton(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: 'تحديث الطلبات',
                ),
              ],
            ),
            if (isFinancialStatementProvider) ...[
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: DughryColors.royalNavyDeep,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: DughryColors.borderSubtle),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('عمولة دوجري اليوم على الطلبات المكتملة: ${todayCommission.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 3),
                  Text('إجمالي عمولة دوجري المسجلة: ${totalRecordedCommission.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
                  if (_financialLedgerError != null)
                    Text(_financialLedgerError!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 10)),
                  const Text('يُحتسب مبلغ اليوم بعد اكتمال الطلب وتأكيد الدفع والاستلام.',
                    style: TextStyle(color: DughryColors.textLight, fontSize: 10)),
                ]),
              ),
              const SizedBox(height: 10),
              Text('كشف الحساب المالي — $providerDepartmentLabel',
                style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                ChoiceChip(label: const Text('يومي'), selected: _statementPeriod == 'daily',
                  onSelected: (_) => setState(() => _statementPeriod = 'daily')),
                ChoiceChip(label: const Text('أسبوعي'), selected: _statementPeriod == 'weekly',
                  onSelected: (_) => setState(() => _statementPeriod = 'weekly')),
                ChoiceChip(label: const Text('شهري'), selected: _statementPeriod == 'monthly',
                  onSelected: (_) => setState(() => _statementPeriod = 'monthly')),
              ]),
              Container(
                margin: const EdgeInsets.only(top: 8, bottom: 4),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: DughryColors.beigeRaised,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('عدد الحركات: ${statementRows.length}',
                    style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('إجمالي قيمة الطلبات: ${statementServiceValue.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w700)),
                  Text('مستحق دوجري: ${statementCommission.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
                  Text('صافي مستحق مؤدي الخدمة: ${providerNetAmount.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w700)),
                ]),
              ),
              if (statementRows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('لا توجد حركات مالية في الفترة المحددة.',
                    style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
                )
              else
                ...statementRows.map((entry) {
                  final completed = DateTime.tryParse(entry['completed_at']?.toString() ?? '')?.toLocal();
                  final dateTime = completed == null ? '—' :
                    '${completed.day.toString().padLeft(2, '0')}/${completed.month.toString().padLeft(2, '0')}/${completed.year} • ${completed.hour.toString().padLeft(2, '0')}:${completed.minute.toString().padLeft(2, '0')}';
                  final serviceValue = (entry['service_value'] as num?)?.toDouble() ?? 0;
                  final rate = (entry['dughry_rate'] as num?)?.toDouble() ?? 0;
                  final commissionValue = (entry['dughry_amount'] as num?)?.toDouble() ?? 0;
                  return Card(
                    color: DughryColors.beigeRaised,
                    margin: const EdgeInsets.only(top: 6),
                    child: ListTile(
                      dense: true,
                      title: Text('طلب ${entry['order_id'] ?? '—'} • عمولة ${commissionValue.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800, fontSize: 11)),
                      subtitle: Text('التاريخ والساعة: $dateTime\n'
                        'العميل: ${entry['customer_full_name'] ?? '—'} • ${entry['service_summary'] ?? providerDepartmentLabel}\n'
                        'قيمة الطلب: ${serviceValue.toStringAsFixed(2)} ج.م • نسبة دوجري: ${rate.toStringAsFixed(2)}%',
                        style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                    ),
                  );
                }),
            ],
            if (_orders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('لا توجد طلبات جديدة حتى الآن.',
                  style: TextStyle(color: DughryColors.inkText)),
              )
            else
              ..._orders.map((order) => Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: DughryColors.royalNavyDeep,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: DughryColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('طلب ${order.orderId}',
                      style: const TextStyle(color: DughryColors.textLight,
                        fontWeight: FontWeight.w900)),
                    const SizedBox(height: 6),
                    Text(order.itemsSummary.isEmpty ? order.summaryText : order.itemsSummary,
                      style: const TextStyle(color: DughryColors.textLight, height: 1.5)),
                    const SizedBox(height: 5),
                    Text('العميل: ${order.customerFullName} • ${order.customerPhone}',
                      style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
                    Text('العنوان: ${order.governorateAr} - ${order.addressText}',
                      style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
                    if (order.serviceScheduledAt != null)
                      Text(
                        'الموعد المطلوب: ${order.serviceScheduledAt!.toLocal().toString().substring(0, 16)} • ${_professionalServiceModeLabel(order.serviceMode)}' +
                        (order.serviceNotes.isEmpty ? '' : '\nملاحظات العميل: ${order.serviceNotes}'),
                        style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800)),
                    if (order.isProfessionalService)
                      Text('حالة الحجز: ${DughryProfessionalServiceFlow.bookingStatusLabel(order.serviceBookingStatus)}',
                        style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800)),
                    Text(
                      order.paymentStatus == 'confirmed'
                          ? 'الدفع: تم تأكيده من العميل والتاجر'
                          : order.customerPaidAt != null && order.merchantPaidAt == null
                              ? 'الدفع: العميل أكد الدفع — أكد التحصيل بعد استلام المبلغ'
                              : order.merchantPaidAt != null && order.customerPaidAt == null
                                  ? 'الدفع: أكدت التحصيل — بانتظار تأكيد العميل'
                                  : 'الدفع: بانتظار تأكيد الطرفين',
                      style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Expanded(child: Text(order.statusText,
                          style: const TextStyle(color: DughryColors.goldBright,
                            fontWeight: FontWeight.w800))),
                        Text('${order.totalAmount.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(color: DughryColors.textLight,
                            fontWeight: FontWeight.w900)),
                      ],
                    ),
                    if (isFinancialStatementProvider) ...[
                      const SizedBox(height: 5),
                      Text('قيمة الخدمة: ${order.totalAmount.toStringAsFixed(2)} ج.م • نسبة دوجري: ${order.commissionRate.toStringAsFixed(2)}% • عمولة دوجري: ${order.commissionAmount.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(color: DughryColors.goldBright, fontSize: 11,
                          fontWeight: FontWeight.w800)),
                    ],
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 6, children: _actions(order)),
                  ],
                ),
              )),
          ],
        ),
      ),
    );
  }
}

class _ProviderCatalogPanel extends StatefulWidget {
  final UserRoleType role;
  const _ProviderCatalogPanel({required this.role});
  @override
  State<_ProviderCatalogPanel> createState() => _ProviderCatalogPanelState();
}

class _ProviderCatalogPanelState extends State<_ProviderCatalogPanel> {
  static const List<Map<String, String>> _supermarketStarterProducts = [
    {'name':'أرز أبيض 1 كيلو','group':'الحبوب والأرز','unit':'للكيلو'},
    {'name':'أرز مصري 1 كيلو','group':'الحبوب والأرز','unit':'للكيلو'},
    {'name':'مكرونة 400 جرام','group':'المكرونة والحبوب','unit':'للعبوة'},
    {'name':'مكرونة 1 كيلو','group':'المكرونة والحبوب','unit':'للكيلو'},
    {'name':'دقيق أبيض 1 كيلو','group':'الدقيق والمخبوزات','unit':'للكيلو'},
    {'name':'سكر أبيض 1 كيلو','group':'السكر والمحليات','unit':'للكيلو'},
    {'name':'ملح طعام 1 كيلو','group':'التوابل والملح','unit':'للكيلو'},
    {'name':'عدس أصفر 1 كيلو','group':'البقوليات','unit':'للكيلو'},
    {'name':'فول تدميس 1 كيلو','group':'البقوليات','unit':'للكيلو'},
    {'name':'فاصوليا بيضاء 1 كيلو','group':'البقوليات','unit':'للكيلو'},
    {'name':'حمص 1 كيلو','group':'البقوليات','unit':'للكيلو'},
    {'name':'زيت عباد الشمس 1 لتر','group':'الزيوت والسمن','unit':'للتر'},
    {'name':'زيت ذرة 1 لتر','group':'الزيوت والسمن','unit':'للتر'},
    {'name':'سمن نباتي 700 جرام','group':'الزيوت والسمن','unit':'للعبوة'},
    {'name':'زبدة 200 جرام','group':'الزيوت والسمن','unit':'للعبوة'},
    {'name':'شاي أسود 250 جرام','group':'الشاي والقهوة','unit':'للعبوة'},
    {'name':'قهوة مطحونة 100 جرام','group':'الشاي والقهوة','unit':'للعبوة'},
    {'name':'نسكافيه 100 جرام','group':'الشاي والقهوة','unit':'للعبوة'},
    {'name':'لبن كامل الدسم 1 لتر','group':'الألبان والجبن','unit':'للعبوة'},
    {'name':'لبن نصف دسم 1 لتر','group':'الألبان والجبن','unit':'للعبوة'},
    {'name':'زبادي 105 جرام','group':'الألبان والجبن','unit':'للعلبة'},
    {'name':'جبنة بيضاء 500 جرام','group':'الألبان والجبن','unit':'للعبوة'},
    {'name':'جبنة رومي 250 جرام','group':'الألبان والجبن','unit':'للعبوة'},
    {'name':'جبنة مثلثات','group':'الألبان والجبن','unit':'للعبوة'},
    {'name':'بيض 30 قطعة','group':'الألبان والبيض','unit':'للكرتونة'},
    {'name':'بيض 15 قطعة','group':'الألبان والبيض','unit':'للعبوة'},
    {'name':'مياه معدنية 1.5 لتر','group':'المياه والمشروبات','unit':'للزجاجة'},
    {'name':'مياه معدنية 600 مل','group':'المياه والمشروبات','unit':'للزجاجة'},
    {'name':'مشروب غازي 1 لتر','group':'المياه والمشروبات','unit':'للزجاجة'},
    {'name':'عصير 1 لتر','group':'العصائر','unit':'للعبوة'},
    {'name':'عصير صغير 200 مل','group':'العصائر','unit':'للعبوة'},
    {'name':'صلصة طماطم 300 جرام','group':'المعلبات','unit':'للعبوة'},
    {'name':'تونة 140 جرام','group':'المعلبات','unit':'للعلبة'},
    {'name':'فول مدمس معلب 400 جرام','group':'المعلبات','unit':'للعلبة'},
    {'name':'ذرة حلوة معلبة 340 جرام','group':'المعلبات','unit':'للعلبة'},
    {'name':'مربى 400 جرام','group':'المعلبات','unit':'للبرطمان'},
    {'name':'عسل أسود 500 جرام','group':'المعلبات والمحليات','unit':'للعبوة'},
    {'name':'بسكويت سادة','group':'البسكويت والحلويات','unit':'للعبوة'},
    {'name':'بسكويت ويفر','group':'البسكويت والحلويات','unit':'للعبوة'},
    {'name':'شوكولاتة','group':'البسكويت والحلويات','unit':'للقطعة'},
    {'name':'شيبسي صغير','group':'التسالي والمقرمشات','unit':'للكيس'},
    {'name':'لب وسوداني 100 جرام','group':'التسالي والمقرمشات','unit':'للعبوة'},
    {'name':'خبز بلدي','group':'المخبوزات','unit':'للرغيف'},
    {'name':'توست أبيض','group':'المخبوزات','unit':'للعبوة'},
    {'name':'مناديل ورقية','group':'الورقيات','unit':'للعبوة'},
    {'name':'مناديل مطبخ','group':'الورقيات','unit':'للرول'},
    {'name':'ورق تواليت','group':'الورقيات','unit':'للعبوة'},
    {'name':'سائل غسيل أطباق 1 لتر','group':'المنظفات','unit':'للعبوة'},
    {'name':'مسحوق غسيل 2.5 كيلو','group':'المنظفات','unit':'للعبوة'},
    {'name':'مطهر أرضيات 1 لتر','group':'المنظفات','unit':'للعبوة'},
    {'name':'كلور 1 لتر','group':'المنظفات','unit':'للعبوة'},
    {'name':'صابون استحمام','group':'العناية الشخصية','unit':'للقطعة'},
    {'name':'شامبو 400 مل','group':'العناية الشخصية','unit':'للعبوة'},
    {'name':'معجون أسنان','group':'العناية الشخصية','unit':'للعبوة'},
    {'name':'فرشاة أسنان','group':'العناية الشخصية','unit':'للقطعة'},
    {'name':'حفاضات أطفال','group':'مستلزمات الأطفال','unit':'للعبوة'},
    {'name':'مناديل مبللة للأطفال','group':'مستلزمات الأطفال','unit':'للعبوة'},
    {'name':'أكياس قمامة','group':'مستلزمات المنزل','unit':'للرول'},
    {'name':'أعواد ثقاب','group':'مستلزمات المنزل','unit':'للعلبة'},
    {'name':'بطاريات AA','group':'مستلزمات المنزل','unit':'للعبوة'},
    {'name':'خل أبيض 1 لتر','group':'الخل والتوابل','unit':'للعبوة'},
    {'name':'فلفل أسود 50 جرام','group':'الخل والتوابل','unit':'للعبوة'},
    {'name':'كمون 50 جرام','group':'الخل والتوابل','unit':'للعبوة'},
  ];

  String? _providerId;
  String _categoryKey = '';
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null) { if (mounted) setState(() { _loading = false; _providerId = null; }); return; }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final applications = await dughrySupabase.from('registration_requests')
          .select('id,role,provider_type')
          .eq('user_id', user.id)
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .limit(100);
      String? providerId;
      Map<String, dynamic>? directory;
      for (final raw in applications as List) {
        final application = Map<String, dynamic>.from(raw as Map);
        final candidateId = application['id'] as String?;
        if (candidateId == null) continue;
        final candidateDirectory = await dughrySupabase.from('provider_directory')
            .select('category_key')
            .eq('provider_id', candidateId)
            .maybeSingle();
        final resolved = UserRoleType.fromProviderRecord(
          providerType: application['provider_type'] as String?,
          storedRole: application['role'] as String?,
          categoryKey: candidateDirectory?['category_key'] as String?,
        );
        if (resolved == widget.role) {
          providerId = candidateId;
          directory = candidateDirectory;
          break;
        }
      }
      if (providerId == null) {
        if (mounted) setState(() { _providerId = null; _items = []; _loading = false; });
        return;
      }
      final categoryKey = directory?['category_key'] as String? ?? widget.role.categoryKey;
      var rows = await dughrySupabase.from('provider_catalog_items')
          .select('id,name,price,unit_label,status,description,image_url')
          .eq('provider_id', providerId).order('created_at', ascending: false);
      if (widget.role == UserRoleType.supermarketOwner) {
        // Keep the supermarket catalogue isolated from any other provider category.
        rows = await dughrySupabase.from('provider_catalog_items')
            .select('id,name,price,unit_label,status,description,image_url')
            .eq('provider_id', providerId)
            .eq('category_key', 'supermarkets')
            .order('created_at', ascending: false);
        final existingNames = (rows as List)
            .map((row) => (row as Map)['name']?.toString().trim().toLowerCase() ?? '')
            .toSet();
        final missingProducts = _supermarketStarterProducts.where((product) =>
            !existingNames.contains(product['name']!.trim().toLowerCase())).map((product) => {
              'provider_id': providerId,
              'category_key': 'supermarkets',
              'name': product['name'],
              'description': product['group'],
              'price': 0,
              'unit_label': product['unit'],
              'status': 'sold',
            }).toList();
        if (missingProducts.isNotEmpty) {
          await dughrySupabase.from('provider_catalog_items').insert(missingProducts);
          rows = await dughrySupabase.from('provider_catalog_items')
              .select('id,name,price,unit_label,status,description,image_url')
              .eq('provider_id', providerId)
              .eq('category_key', 'supermarkets')
              .order('created_at', ascending: false);
        }
      }
      if (mounted) setState(() {
        _providerId = providerId;
        _categoryKey = categoryKey;
        _items = (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() { _loading = false; _error = 'تعذر تحميل قائمة منتجاتك: $error'; });
    }
  }

  Future<void> _editTransportPricing() async {
    Map<String, dynamic>? current;
    for (final item in _items) {
      if (item['name'] == 'تسعيرة النقل' || item['name'] == 'خدمة نقل') {
        current = item;
        break;
      }
    }
    if (current == null && _items.isNotEmpty) current = _items.first;
    final price = TextEditingController(
      text: (current?['price'] as num?)?.toString() ?? '',
    );
    final distance = TextEditingController(
      text: (current?['description'] as String? ?? '')
          .replaceFirst('المسافة المتاحة:', '')
          .replaceFirst('كم', '')
          .trim(),
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFFFFFDF7),
        title: const Text(
          'سعر المشوار والمسافة',
          style: TextStyle(color: Color(0xFF123B32), fontWeight: FontWeight.w900),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Color(0xFF1B3029)),
              decoration: const InputDecoration(
                labelText: 'سعر المشوار بالجنيه',
                filled: true,
                fillColor: Color(0xFFFFFDF7),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: distance,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Color(0xFF1B3029)),
              decoration: const InputDecoration(
                labelText: 'المسافة المتاحة بالكيلومتر',
                filled: true,
                fillColor: Color(0xFFFFFDF7),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'يمكنك تعديل السعر والمسافة بنفسك. باقي بياناتك ومركبتك لا تتغير إلا بعد موافقة الإدارة.',
              style: TextStyle(color: Color(0xFF5E665E), fontSize: 11),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final parsedPrice = double.tryParse(price.text.trim().replaceAll(',', '.'));
              final parsedDistance = double.tryParse(distance.text.trim().replaceAll(',', '.'));
              if (parsedPrice == null || parsedPrice <= 0 ||
                  parsedDistance == null || parsedDistance <= 0) return;
              Navigator.pop(dialogContext, true);
            },
            child: const Text('حفظ السعر والمسافة'),
          ),
        ],
      ),
    );
    if (saved == true && _providerId != null) {
      try {
        final parsedPrice = double.parse(price.text.trim().replaceAll(',', '.'));
        final parsedDistance = double.parse(distance.text.trim().replaceAll(',', '.'));
        final description = 'المسافة المتاحة: ${parsedDistance.toStringAsFixed(parsedDistance == parsedDistance.roundToDouble() ? 0 : 2)} كم';
        if (current == null) {
          await dughrySupabase.from('provider_catalog_items').insert({
            'provider_id': _providerId,
            'name': 'خدمة نقل',
            'description': description,
            'category_key': _categoryKey,
            'price': parsedPrice,
            'unit_label': 'لكل مشوار حتى ${parsedDistance.toStringAsFixed(parsedDistance == parsedDistance.roundToDouble() ? 0 : 2)} كم',
            'status': 'active',
          });
        } else {
          await dughrySupabase.from('provider_catalog_items')
              .update({
                'price': parsedPrice,
                'description': description,
                'unit_label': 'لكل مشوار حتى ${parsedDistance.toStringAsFixed(parsedDistance == parsedDistance.roundToDouble() ? 0 : 2)} كم',
              })
              .eq('id', current['id'] as String)
              .eq('provider_id', _providerId!);
        }
        await _refresh();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم حفظ سعر المشوار والمسافة مباشرة دون انتظار موافقة الإدارة.')),
          );
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تعذر حفظ السعر والمسافة: $error')),
          );
        }
      }
    }
    price.dispose();
    distance.dispose();
  }

  Future<void> _addItem() async {
    final name = TextEditingController();
    final price = TextEditingController();
    final unit = TextEditingController(text: widget.role.defaultUnitLabel);
    final description = TextEditingController();
    XFile? pickedImage;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: Text('إضافة ${widget.role.catalogItemLabel} جديد', style: const TextStyle(color: DughryColors.goldBright)),
        content: SingleChildScrollView(child: StatefulBuilder(
          builder: (dialogContext, setDialogState) => Column(mainAxisSize: MainAxisSize.min, children: [
          OutlinedButton.icon(
            onPressed: () async {
              final file = await ImagePicker().pickImage(
                source: ImageSource.gallery, imageQuality: 82, maxWidth: 1400,
              );
              if (file != null) setDialogState(() => pickedImage = file);
            },
            icon: const Icon(Icons.add_photo_alternate_rounded),
            label: Text(pickedImage == null ? 'إضافة صورة للصنف' : 'تغيير صورة الصنف'),
          ),
          if (pickedImage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(File(pickedImage!.path), height: 110, fit: BoxFit.cover),
              ),
            ),
          TextField(controller: name, decoration: InputDecoration(labelText: 'اسم ${widget.role.catalogItemLabel}')) ,
          TextField(
            controller: price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'السعر بالجنيه',
              helperText: widget.role == UserRoleType.supermarketOwner
                  ? 'اتركه فارغًا أو اكتب صفرًا إذا لم يتوفر'
                  : null,
            ),
          ),
          TextField(controller: unit, decoration: InputDecoration(labelText: 'وحدة ${widget.role.catalogItemLabel}')) ,
          TextField(controller: description, maxLines: 2, decoration: InputDecoration(labelText: widget.role == UserRoleType.clothingShopOwner ? 'المقاسات والألوان والتفاصيل (اختياري)' : 'وصف مختصر (اختياري)')) ,
        ]))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () {
            final isSupermarket = widget.role == UserRoleType.supermarketOwner;
            final rawPrice = price.text.trim().replaceAll(',', '.');
            final parsed = isSupermarket && rawPrice.isEmpty
                ? 0.0
                : double.tryParse(rawPrice);
            if (name.text.trim().isEmpty ||
                parsed == null ||
                !parsed.isFinite ||
                parsed < 0 ||
                (!isSupermarket && parsed <= 0)) return;
            Navigator.pop(dialogContext, true);
          }, child: const Text('حفظ الصنف')),
        ],
      ),
    );
    if (saved == true && _providerId != null) {
      final rawPrice = price.text.trim().replaceAll(',', '.');
      final parsed = widget.role == UserRoleType.supermarketOwner && rawPrice.isEmpty
          ? 0.0
          : double.parse(rawPrice);
      try {
        final user = dughrySupabase.auth.currentUser;
        if (user == null) throw StateError('انتهت جلسة التاجر. سجل الدخول مرة أخرى.');
        String? imageUrl;
        if (pickedImage != null) {
          final extension = pickedImage!.path.toLowerCase().split('.').last;
          final mimeType = extension == 'png' ? 'image/png' : 'image/jpeg';
          final objectPath = '${user.id}/catalog/${DateTime.now().microsecondsSinceEpoch}.${extension == 'png' ? 'png' : 'jpg'}';
          final bytes = await File(pickedImage!.path).readAsBytes();
          await dughrySupabase.storage.from('market-listings').uploadBinary(
            objectPath, bytes, fileOptions: FileOptions(contentType: mimeType),
          );
          imageUrl = dughrySupabase.storage.from('market-listings').getPublicUrl(objectPath);
        }
        await dughrySupabase.from('provider_catalog_items').insert({
          'provider_id': _providerId,
          'name': name.text.trim(),
          'description': description.text.trim(),
          'category_key': _categoryKey,
          'price': parsed,
          'unit_label': unit.text.trim().isEmpty ? widget.role.defaultUnitLabel : unit.text.trim(),
          'image_url': imageUrl,
          'status': widget.role == UserRoleType.supermarketOwner && parsed == 0
              ? 'sold'
              : 'active',
        });
        await _refresh();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حفظ ${widget.role.catalogItemLabel} وسعره في مساحة دوجري الخاصة بك.')));
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ الصنف: $error')));
      }
    }
    name.dispose(); price.dispose(); unit.dispose(); description.dispose();
  }

  Future<void> _editItem(Map<String, dynamic> item) async {
    if (widget.role == UserRoleType.supermarketOwner) {
      final priceController = TextEditingController(
        text: ((item['price'] as num?)?.toDouble() ?? 0) > 0
            ? (item['price'] as num).toString()
            : '',
      );
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: Text(item['name']?.toString() ?? 'تعديل سعر المنتج',
              style: const TextStyle(color: DughryColors.goldBright)),
          content: TextField(
            controller: priceController,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'السعر بالجنيه',
              hintText: 'اتركه فارغًا أو اكتب صفرًا إذا لم يتوفر',
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('حفظ')),
          ],
        ),
      );
      if (saved == true && _providerId != null) {
        final rawPrice = priceController.text.trim().replaceAll(',', '.');
        final parsed = rawPrice.isEmpty ? 0.0 : double.tryParse(rawPrice);
        if (parsed == null || !parsed.isFinite || parsed < 0) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('أدخل سعرًا صحيحًا أو اتركه فارغًا لعدم التوفر.')));
        } else {
          try {
            await dughrySupabase.from('provider_catalog_items').update({
              'price': parsed,
              'status': parsed > 0 ? 'active' : 'sold',
            }).eq('id', item['id'] as String).eq('provider_id', _providerId!);
            await _refresh();
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(parsed > 0
                  ? 'تم حفظ السعر وإتاحة المنتج للعملاء.'
                  : 'تم تسجيل المنتج غير متوفر ولن يظهر للعملاء.')));
          } catch (error) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('تعذر حفظ سعر المنتج: $error')));
          }
        }
      }
      priceController.dispose();
      return;
    }
    final name = TextEditingController(text: item['name'] as String? ?? '');
    final price = TextEditingController(text: (item['price'] as num?)?.toString() ?? '');
    final unit = TextEditingController(text: item['unit_label'] as String? ?? widget.role.defaultUnitLabel);
    final description = TextEditingController(text: item['description'] as String? ?? '');
    var status = item['status'] as String? ?? 'active';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('تعديل المنتج أو الخدمة', style: TextStyle(color: DughryColors.goldBright)),
        content: StatefulBuilder(builder: (dialogContext, setDialogState) => SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'الاسم')),
            TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'السعر بالجنيه')),
            TextField(controller: unit, decoration: const InputDecoration(labelText: 'وحدة السعر')),
            TextField(controller: description, maxLines: 2, decoration: InputDecoration(labelText: widget.role == UserRoleType.clothingShopOwner ? 'المقاسات والألوان والتفاصيل' : 'الوصف')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: status,
              decoration: const InputDecoration(labelText: 'حالة العرض'),
              items: const [
                DropdownMenuItem(value: 'active', child: Text('متاح للعملاء')),
                DropdownMenuItem(value: 'sold', child: Text('غير متاح / تم البيع')),
                DropdownMenuItem(value: 'suspended', child: Text('موقوف مؤقتاً')),
              ],
              onChanged: (value) { if (value != null) setDialogState(() => status = value); },
            ),
          ]),
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () {
            final parsed = double.tryParse(price.text.trim().replaceAll(',', '.'));
            if (name.text.trim().isEmpty || parsed == null || parsed <= 0) return;
            Navigator.pop(dialogContext, true);
          }, child: const Text('حفظ التعديل')),
        ],
      ),
    );
    if (saved == true && _providerId != null) {
      try {
        final parsed = double.parse(price.text.trim().replaceAll(',', '.'));
        await dughrySupabase.from('provider_catalog_items').update({
          'name': name.text.trim(),
          'price': parsed,
          'unit_label': unit.text.trim().isEmpty ? widget.role.defaultUnitLabel : unit.text.trim(),
          'description': description.text.trim(),
          'status': status,
        }).eq('id', item['id'] as String).eq('provider_id', _providerId!);
        await _refresh();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث المنتج أو الخدمة والسعر والحالة.')));
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحديث المنتج أو الخدمة: $error')));
      }
    }
    name.dispose(); price.dispose(); unit.dispose(); description.dispose();
  }

  Future<void> _deleteItem(String id) async {
    try {
      await dughrySupabase.from('provider_catalog_items').delete().eq('id', id).eq('provider_id', _providerId!);
      await _refresh();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حذف الصنف: $error')));
    }
  }

  @override
  void didUpdateWidget(covariant _ProviderCatalogPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.role != widget.role) {
      _providerId = null;
      _categoryKey = '';
      _items = [];
      _loading = true;
      _error = null;
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Card(child: Padding(padding: EdgeInsets.all(14), child: Center(child: CircularProgressIndicator())));
    if (_error != null) return Card(
      color: widget.role == UserRoleType.transportProvider ? const Color(0xFFFFFDF7) : null,
      child: ListTile(
        title: const Text('مساحتك الخاصة'),
        subtitle: Text(_error!, style: TextStyle(color: widget.role == UserRoleType.transportProvider ? const Color(0xFF1B3029) : null)),
        trailing: IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
      ),
    );
    if (_providerId == null) {
      return Card(
        color: widget.role == UserRoleType.transportProvider ? const Color(0xFFFFFDF7) : DughryColors.royalNavyCard,
        child: ListTile(
          title: Text('مساحتك الخاصة', style: TextStyle(color: widget.role == UserRoleType.transportProvider ? const Color(0xFF123B32) : null)),
          subtitle: Text('ستظهر بعد اعتماد حساب مقدم الخدمة. اضغط تحديث بعد وصول الموافقة.', style: TextStyle(color: widget.role == UserRoleType.transportProvider ? const Color(0xFF1B3029) : null)),
          trailing: IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, color: DughryColors.goldBright),
            tooltip: 'تحديث حالة الحساب',
          ),
        ),
      );
    }
    if (widget.role == UserRoleType.supermarketOwner) {
      final available = _items.where((item) =>
          item['status'] == 'active' && ((item['price'] as num?)?.toDouble() ?? 0) > 0).length;
      final grouped = <String, List<Map<String, dynamic>>>{};
      for (final item in _items) {
        final group = item['description']?.toString().trim().isNotEmpty == true
            ? item['description'].toString() : 'منتجات أخرى';
        (grouped[group] ??= []).add(item);
      }
      return Card(
        color: DughryColors.beigeSurface,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Expanded(child: Text('قائمة السوبر ماركت الجاهزة',
                  style: TextStyle(color: DughryColors.goldBright,
                      fontWeight: FontWeight.w900, fontSize: 16))),
              IconButton(onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded, color: DughryColors.goldBright)),
              IconButton(onPressed: _addItem,
                  icon: const Icon(Icons.add_circle_rounded, color: DughryColors.goldBright),
                  tooltip: 'إضافة منتج غير موجود'),
            ]),
            Text('منتجات جاهزة: ${_items.length} • المتاح عندك: $available',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
            const SizedBox(height: 5),
            const Text('اكتب سعر المنتج فقط. السعر الفارغ أو صفر يعني غير متوفر ولن يظهر للعميل.',
                style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
            const SizedBox(height: 10),
            ...grouped.entries.map((entry) => ExpansionTile(
              initiallyExpanded: true,
              tilePadding: EdgeInsets.zero,
              title: Text(entry.key, style: const TextStyle(
                  color: DughryColors.royalNavyDeep, fontWeight: FontWeight.w900)),
              children: entry.value.map((item) {
                final price = (item['price'] as num?)?.toDouble() ?? 0;
                final isAvailable = item['status'] == 'active' && price > 0;
                return ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                  title: Text(item['name']?.toString() ?? 'منتج',
                      style: const TextStyle(color: DughryColors.inkText,
                          fontWeight: FontWeight.w800)),
                  subtitle: Text(item['unit_label']?.toString() ?? 'للقطعة',
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                  trailing: SizedBox(
                    width: 112,
                    child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Expanded(child: Text(isAvailable
                          ? '${price.toStringAsFixed(2)} ج.م'
                          : 'غير متوفر',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: isAvailable ? const Color(0xFF287A58) : Colors.deepOrange,
                            fontSize: 10, fontWeight: FontWeight.w800))),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _editItem(item),
                        icon: const Icon(Icons.edit_outlined, color: DughryColors.goldBright),
                        tooltip: 'تعديل السعر أو التوفر',
                      ),
                    ]),
                  ),
                );
              }).toList(),
            )),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: _addItem,
                icon: const Icon(Icons.add), label: const Text('إضافة منتج غير موجود في القائمة')),
          ]),
        ),
      );
    }
    if (widget.role == UserRoleType.transportProvider) {
      Map<String, dynamic>? pricing;
      for (final item in _items) {
        if (item['name'] == 'تسعيرة النقل' || item['name'] == 'خدمة نقل') {
          pricing = item;
          break;
        }
      }
      if (pricing == null && _items.isNotEmpty) pricing = _items.first;
      return Card(
        color: const Color(0xFFFFFDF7),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'إدارة نشاط النقل',
                style: TextStyle(color: Color(0xFF123B32), fontWeight: FontWeight.w900, fontSize: 16),
              ),
              const SizedBox(height: 8),
              if (pricing == null)
                const Text(
                  'حدد سعر المشوار والمسافة المتاحة حتى تظهر التسعيرة للعملاء.',
                  style: TextStyle(color: Color(0xFF1B3029)),
                )
              else ...[
                Text(
                  'السعر: ${(pricing['price'] as num).toStringAsFixed(2)} جنيه لكل مشوار',
                  style: const TextStyle(color: Color(0xFF1B3029), fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  pricing['description'] as String? ?? '',
                  style: const TextStyle(color: Color(0xFF5E665E)),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _editTransportPricing,
                icon: const Icon(Icons.price_change_rounded),
                label: Text(pricing == null ? 'تحديد السعر والمسافة' : 'تعديل السعر والمسافة'),
              ),
              const SizedBox(height: 6),
              const Text(
                'هذه هي البيانات الوحيدة التي تعدلها مباشرة. تغيير الاسم أو الصورة أو بيانات المركبة والرخص والمعلومات الأساسية يحتاج موافقة الإدارة.',
                style: TextStyle(color: Color(0xFF5E665E), fontSize: 11),
              ),
            ],
          ),
        ),
      );
    }
    return Card(color: DughryColors.beigeSurface, child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text('إدارة المنتجات والخدمات — ${widget.role.labelAr}', style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 15))),
        IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
        IconButton(onPressed: _addItem, icon: const Icon(Icons.add_circle_rounded, color: DughryColors.goldBright), tooltip: 'إضافة صنف'),
      ]),
      if (_items.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('أضف أول ${widget.role.catalogItemLabel} وسعره حتى يظهر للعملاء في القسم.', style: const TextStyle(color: DughryColors.inkText)))
      else ..._items.map((item) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: item['image_url'] == null || (item['image_url'] as String).isEmpty
            ? const CircleAvatar(child: Icon(Icons.shopping_bag_rounded))
            : ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(item['image_url'] as String, width: 52, height: 52, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const CircleAvatar(child: Icon(Icons.broken_image_outlined))),
              ),
        title: Text(item['name'] as String? ?? 'صنف', style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
        subtitle: Text('${(item['price'] as num).toStringAsFixed(2)} ج.م • ${item['unit_label'] ?? 'لكل قطعة'} • ${item['status']}', style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
        trailing: Wrap(spacing: 2, children: [
          IconButton(onPressed: () => _editItem(item), icon: const Icon(Icons.edit_outlined, color: DughryColors.goldBright), tooltip: 'تعديل السعر والبيانات والحالة'),
          IconButton(onPressed: () => _deleteItem(item['id'] as String), icon: const Icon(Icons.delete_outline_rounded, color: DughryColors.crimsonRed), tooltip: 'حذف'),
        ]),
      )),
    ])));
  }
}
class _AdminPreviewPanel extends StatefulWidget {
  final VoidCallback onLogout;
  const _AdminPreviewPanel({required this.onLogout});

  @override
  State<_AdminPreviewPanel> createState() => _AdminPreviewPanelState();
}

class _AdminPreviewPanelState extends State<_AdminPreviewPanel> {
  String _areaGovId = 'cairo';
  String _selectedAdminSection = 'home';
  bool _loadingRemoteRequests = true;
  String? _remoteRequestsError;
  final TextEditingController _areaSearchController = TextEditingController();
  bool _loadingCustomers = false;
  String? _customersError;
  List<Map<String, dynamic>> _customers = [];
  final TextEditingController _customerSearchController = TextEditingController();
  String _customerSearchTerm = '';
  String _customerStatusFilter = 'all';
  bool _hasMoreCustomers = false;
  bool _loadingMoreCustomers = false;
  int _customerLoadRequestId = 0;
  static const int _customerPageSize = 20;
  List<Map<String, dynamic>> _pendingProfileChanges = [];
  bool _loadingRemoteOrders = false;
  String? _remoteOrdersError;
  final Set<String> _restaurantOrderIds = {};
  bool _loadingMonitoring = false;
  String? _monitoringError;
  List<Map<String, dynamic>> _monitoringOrders = [];
  final Map<String, String> _monitoringProviderNames = {};
  final TextEditingController _providerSearchController = TextEditingController();
  String _providerRoleFilter = 'all';
  String _providerStatusFilter = 'all';
  int _providerVisibleLimit = 20;
  final Set<String> _providerStatusUpdatingIds = {};

  @override
  void initState() {
    super.initState();
    DughryNotificationStore.items.addListener(_handleAdminNotificationsChanged);
    _loadRemoteRequests();
  }

  void _handleAdminNotificationsChanged() {
    if (!mounted || DughryPortalStore.isAdminPreviewSession) return;
    unawaited(_loadRemoteRequests());
    if (_selectedAdminSection == 'monitoring') unawaited(_loadMonitoringData());
  }

  Future<void> _loadRemoteRequests() async {
    if (DughryPortalStore.isAdminPreviewSession) {
      if (mounted) {
        setState(() {
          _loadingRemoteRequests = false;
          _remoteRequestsError = null;
        });
      }
      return;
    }
    try {
      await DughryPortalStore.refreshRemoteRequests();
      await DughryMarketplaceStore.refreshRemoteAdminListings();
      await DughryAppStateStore.refreshRemoteOrders();
      await _loadCustomers();
      if (DughryPortalStore.isAdminAuthenticated) {
        final changes = await dughryAdminSupabase
            .from('provider_profile_change_requests')
            .select('id,provider_request_id,provider_user_id,requested_changes,submitted_at')
            .eq('status', 'pending')
            .order('submitted_at', ascending: false);
        final generalProviderIds = DughryPortalStore.records
            .where((record) => record.role.isProvider)
            .map((record) => record.id)
            .toSet();
        _pendingProfileChanges = (changes as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .where((row) => generalProviderIds.contains(
                row['provider_request_id'] as String? ?? ''))
            .toList();
      }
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

  Future<void> _refreshAdminOrders() async {
    if (DughryPortalStore.isAdminPreviewSession || !DughryPortalStore.isAdminAuthenticated) return;
    if (mounted) setState(() { _loadingRemoteOrders = true; _remoteOrdersError = null; });
    try {
      await DughryAppStateStore.refreshRemoteOrders();
      final restaurantItems = await dughryAdminSupabase
          .from('customer_order_items')
          .select('order_id')
          .eq('category_id', 'restaurants');
      _restaurantOrderIds
        ..clear()
        ..addAll((restaurantItems as List)
            .map((row) => (row as Map)['order_id']?.toString() ?? '')
            .where((id) => id.isNotEmpty));
      if (mounted) setState(() { _loadingRemoteOrders = false; _remoteOrdersError = null; });
    } catch (error) {
      if (mounted) setState(() {
        _loadingRemoteOrders = false;
        _remoteOrdersError = 'تعذر تحديث الطلبات من الخادم: $error';
      });
    }
  }

  Future<void> _loadMonitoringData() async {
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) {
      if (mounted) setState(() {
        _monitoringError = 'المتابعة الحقيقية تحتاج تسجيل الدخول بحساب الإدارة المتصل بالخادم.';
        _loadingMonitoring = false;
      });
      return;
    }
    if (mounted) setState(() { _loadingMonitoring = true; _monitoringError = null; });
    try {
      final rows = await dughryAdminSupabase
          .from('customer_orders')
          .select('order_id,created_at,customer_full_name,customer_phone,summary_text,total_amount,status_text,admin_approval_status,provider_confirmation_status,preparation_status,delivery_status,payment_status,customer_paid_at,merchant_paid_at,customer_received_at,assigned_provider_id,commission_rate,commission_amount,dughry_commission_received_amount,dughry_commission_received_at,dughry_commission_receipt_note')
          .order('created_at', ascending: false)
          .limit(500);
      final parsed = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      final restaurantItems = await dughryAdminSupabase
          .from('customer_order_items')
          .select('order_id')
          .eq('category_id', 'restaurants');
      final restaurantOrderIds = (restaurantItems as List)
          .map((row) => (row as Map)['order_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty).toSet();
      final providerIds = parsed
          .map((row) => row['assigned_provider_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty).toSet().toList();
      final names = <String, String>{};
      if (providerIds.isNotEmpty) {
        final providers = await dughryAdminSupabase
            .from('provider_directory')
            .select('provider_id,display_name')
            .inFilter('provider_id', providerIds);
        for (final raw in providers as List) {
          final row = Map<String, dynamic>.from(raw as Map);
          final id = row['provider_id']?.toString() ?? '';
          if (id.isNotEmpty) names[id] = row['display_name']?.toString() ?? 'مقدم خدمة';
        }
      }
      if (!mounted) return;
      setState(() {
        _monitoringOrders = parsed;
        _restaurantOrderIds
          ..clear()
          ..addAll(restaurantOrderIds);
        _monitoringProviderNames
          ..clear()
          ..addAll(names);
        _loadingMonitoring = false;
        _monitoringError = null;
      });
    } catch (error) {
      if (mounted) setState(() {
        _loadingMonitoring = false;
        _monitoringError = 'تعذر تحميل لوحة المتابعة: $error';
      });
    }
  }

  Future<void> _recordCommissionReceipt(Map<String, dynamic> order) async {
    final expected = (order['commission_amount'] as num?)?.toDouble() ?? 0;
    final alreadyReceived = (order['dughry_commission_received_amount'] as num?)?.toDouble() ?? 0;
    final remaining = (expected - alreadyReceived).clamp(0, double.infinity).toDouble();
    if (remaining <= 0) return;
    final amountController = TextEditingController(text: remaining.toStringAsFixed(2));
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('تسجيل تحصيل عمولة دوجري',
          style: TextStyle(color: DughryColors.inkText)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('الطلب: ${order['order_id']}\nالمتبقي لدوجري: ${remaining.toStringAsFixed(2)} ج.م',
            style: const TextStyle(color: DughryColors.inkText)),
          const SizedBox(height: 10),
          TextField(
            controller: amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'المبلغ الذي استلمته دوجري (ج.م)'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: noteController,
            decoration: const InputDecoration(labelText: 'ملاحظة أو رقم إيصال (اختياري)'),
          ),
          const SizedBox(height: 8),
          const Text('سجّل المبلغ بعد استلامه فعليًا فقط. يمكن تسجيل دفعات جزئية.',
            style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد التحصيل')),
        ],
      ),
    );
    if (confirmed != true) {
      amountController.dispose();
      noteController.dispose();
      return;
    }
    try {
      final amount = double.parse(amountController.text.trim());
      if (amount <= 0 || amount > remaining + 0.001) {
        throw FormatException('أدخل مبلغًا أكبر من صفر ولا يتجاوز المتبقي.');
      }
      final totalReceived = alreadyReceived + amount;
      final note = noteController.text.trim();
      final updated = await dughryAdminSupabase
          .from('customer_orders')
          .update({
            'dughry_commission_received_amount': totalReceived,
            'dughry_commission_received_at': DateTime.now().toUtc().toIso8601String(),
            'dughry_commission_receipt_note': note.isEmpty ? null : note,
          })
          .eq('order_id', order['order_id'].toString())
          .select('order_id');
      if ((updated as List).isEmpty) throw StateError('لم يؤكد الخادم تسجيل التحصيل.');
      await _loadMonitoringData();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تسجيل مبلغ عمولة دوجري على الطلب.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تسجيل التحصيل: $error')),
      );
    } finally {
      amountController.dispose();
      noteController.dispose();
    }
  }

  Widget _buildMonitoringPanel() {
    final orders = _monitoringOrders;
    double value(Map<String, dynamic> row, String key) =>
        (row[key] as num?)?.toDouble() ?? 0;
    final commissionOrders = orders.where((row) {
      final orderId = row['order_id']?.toString() ?? '';
      final isRestaurantOrder = _restaurantOrderIds.contains(orderId);
      if (isRestaurantOrder) {
        return row['status_text'] != 'ملغي' &&
            row['provider_confirmation_status'] != 'declined';
      }
      return row['admin_approval_status'] == 'approved';
    }).toList();
    final totalCommission = commissionOrders.fold<double>(0, (sum, row) => sum + value(row, 'commission_amount'));
    final receivedCommission = commissionOrders.fold<double>(0, (sum, row) => sum + value(row, 'dughry_commission_received_amount'));
    final pendingMerchantCommission = commissionOrders.where((row) => row['merchant_paid_at'] == null)
        .fold<double>(0, (sum, row) => sum + value(row, 'commission_amount'));
    final outstandingCommission = commissionOrders.where((row) => row['merchant_paid_at'] != null)
        .fold<double>(0, (sum, row) => sum + (value(row, 'commission_amount') - value(row, 'dughry_commission_received_amount')).clamp(0, double.infinity).toDouble());
    final awaitingMerchant = commissionOrders.where((row) =>
        row['merchant_paid_at'] == null &&
        (row['customer_paid_at'] != null || row['customer_received_at'] != null)).length;
    final awaitingCustomer = commissionOrders.where((row) =>
        row['merchant_paid_at'] != null && row['customer_paid_at'] == null).length;
    final awaitingReceipt = orders.where((row) =>
        row['delivery_status'] == 'delivered' && row['customer_received_at'] == null).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text('آخر تحديث: ${DateTime.now().toLocal().toString().substring(0, 16)}',
          style: const TextStyle(color: DughryColors.inkText, fontSize: 10))),
        TextButton.icon(
          onPressed: _loadingMonitoring ? null : _loadMonitoringData,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('تحديث الآن'),
        ),
      ]),
      if (_loadingMonitoring) const LinearProgressIndicator(),
      if (_monitoringError != null)
        Padding(padding: const EdgeInsets.only(bottom: 8),
          child: Text(_monitoringError!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 11))),
      GridView.count(
        crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 2.35,
        children: [
          _monitoringMetric('طلبات تحت المتابعة', '${orders.length}', Icons.receipt_long_rounded),
          _monitoringMetric('بانتظار تأكيد التاجر', '$awaitingMerchant', Icons.storefront_rounded),
          _monitoringMetric('بانتظار تأكيد العميل', '$awaitingCustomer', Icons.person_outline_rounded),
          _monitoringMetric('بانتظار تأكيد الاستلام', '$awaitingReceipt', Icons.local_shipping_rounded),
          _monitoringMetric('عمولة دوجري المحسوبة', '${totalCommission.toStringAsFixed(2)} ج.م', Icons.calculate_rounded),
          _monitoringMetric('تم تحصيله لدوجري', '${receivedCommission.toStringAsFixed(2)} ج.م', Icons.verified_rounded),
          _monitoringMetric('عمولة بانتظار تأكيد التاجر', '${pendingMerchantCommission.toStringAsFixed(2)} ج.م', Icons.hourglass_top_rounded),
          _monitoringMetric('مستحق لدوجري بعد تأكيد التاجر', '${outstandingCommission.toStringAsFixed(2)} ج.م', Icons.account_balance_wallet_rounded),
        ],
      ),
      const SizedBox(height: 12),
      _adminSectionTitle('تنبيهات ومراجعة الطلبات'),
      if (orders.isEmpty && !_loadingMonitoring)
        const Text('لا توجد طلبات على الخادم أو لم يتم تحميلها.',
          style: TextStyle(color: DughryColors.inkText)),
      ...orders.map((row) {
        final id = row['order_id']?.toString() ?? '—';
        final providerId = row['assigned_provider_id']?.toString() ?? '';
        final providerName = _monitoringProviderNames[providerId] ??
            (providerId.isEmpty ? 'لم يُحدد بعد' : 'مقدم خدمة');
        final expected = value(row, 'commission_amount');
        final received = value(row, 'dughry_commission_received_amount');
        final due = (expected - received).clamp(0, double.infinity).toDouble();
        final merchantPaid = row['merchant_paid_at'] != null;
        final customerPaid = row['customer_paid_at'] != null;
        final receivedOrder = row['customer_received_at'] != null;
        final isRestaurantOrder = _restaurantOrderIds.contains(id);
        final needsMerchant = !merchantPaid && (customerPaid || receivedOrder) &&
            (isRestaurantOrder
                ? row['status_text'] != 'ملغي' && row['provider_confirmation_status'] != 'declined'
                : row['admin_approval_status'] == 'approved');
        return Card(
          color: DughryColors.beigeSurface,
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('طلب $id',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900))),
                Text('${value(row, 'total_amount').toStringAsFixed(2)} ج.م',
                  style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: 5),
              Text('العميل: ${row['customer_full_name'] ?? 'غير مسجل'} • ${row['customer_phone'] ?? ''}\nمقدم الخدمة: $providerName\nالحالة: ${row['delivery_status'] ?? '—'} • الدفع: ${row['payment_status'] ?? '—'}\nتأكيد العميل: ${customerPaid ? 'مؤكد' : 'لم يؤكد'} • تأكيد التاجر: ${merchantPaid ? 'مؤكد' : 'لم يؤكد'} • استلام العميل: ${receivedOrder ? 'مؤكد' : 'لم يؤكد'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 11, height: 1.5)),
              const Divider(color: DughryColors.borderSubtle),
              Text('نسبة دوجري وقت الطلب: ${value(row, 'commission_rate').toStringAsFixed(2)}% • العمولة: ${expected.toStringAsFixed(2)} ج.م • المحصل لدوجري: ${received.toStringAsFixed(2)} ج.م • المتبقي: ${due.toStringAsFixed(2)} ج.م',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 11, height: 1.5)),
              if (needsMerchant)
                const Text('تنبيه: العميل أكد الدفع/الاستلام والتاجر لم يؤكد التحصيل بعد.',
                  style: TextStyle(color: Colors.orangeAccent, fontSize: 11)),
              if (due > 0 && merchantPaid) ...[
                const SizedBox(height: 6),
                Align(alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => _recordCommissionReceipt(row),
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('تسجيل تحصيل عمولة دوجري'),
                  )),
              ],
              if (row['dughry_commission_receipt_note'] != null &&
                  row['dughry_commission_receipt_note'].toString().isNotEmpty)
                Text('ملاحظة التحصيل: ${row['dughry_commission_receipt_note']}',
                  style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
            ]),
          ),
        );
      }),
    ]);
  }

  Widget _monitoringMetric(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.all(9),
    decoration: BoxDecoration(
      color: DughryColors.beigeSurface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: DughryColors.borderSubtle),
    ),
    child: Row(children: [
      Icon(icon, color: DughryColors.goldBright, size: 21),
      const SizedBox(width: 7),
      Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 14)),
          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
        ])),
    ]),
  );

  Future<void> _loadCustomers({bool loadMore = false}) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession) return;
    if (loadMore && (_loadingCustomers || _loadingMoreCustomers || !_hasMoreCustomers)) return;
    final requestId = ++_customerLoadRequestId;
    final nextOffset = loadMore ? _customers.length : 0;
    final searchTerm = _customerSearchTerm.trim();
    if (mounted) {
      setState(() {
        if (loadMore) {
          _loadingMoreCustomers = true;
        } else {
          _loadingCustomers = true;
          _loadingMoreCustomers = false;
          _customersError = null;
        }
      });
    }
    try {
      // Keep PostgREST filter syntax safe while supporting Arabic/English names and phone numbers.
      final safeTerm = searchTerm
          .replaceAll(RegExp(r'[^a-zA-Z0-9\u0600-\u06FF +\-]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      var request = dughryAdminSupabase
          .from('customer_profiles')
          .select('user_id,full_name,phone,country_ar,governorate_ar,center_ar,workplace_text,created_at,updated_at,account_status,profile_image_path');
      if (_customerStatusFilter != 'all') {
        request = request.eq('account_status', _customerStatusFilter);
      }
      if (safeTerm.isNotEmpty) {
        final pattern = safeTerm.replaceAll(' ', '%');
        request = request.or('full_name.ilike.%$pattern%,phone.ilike.%$pattern%');
      }
      final rows = await request
          .order('created_at', ascending: false)
          .range(nextOffset, nextOffset + _customerPageSize);
      final pageRows = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      final hasMore = pageRows.length > _customerPageSize;
      final visibleRows = pageRows.take(_customerPageSize).toList();
      if (!mounted || requestId != _customerLoadRequestId) return;
      setState(() {
        _customers = loadMore ? [..._customers, ...visibleRows] : visibleRows;
        _hasMoreCustomers = hasMore;
        _loadingCustomers = false;
        _loadingMoreCustomers = false;
      });
    } catch (_) {
      if (mounted && requestId == _customerLoadRequestId) setState(() {
        _customersError = 'تعذر تحميل قائمة العملاء. تحقق من الاتصال وصلاحية الإدارة.';
        _loadingCustomers = false;
        _loadingMoreCustomers = false;
      });
    }
  }

  Future<void> _setCustomerStatus(Map<String, dynamic> customer) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession) return;
    final userId = customer['user_id']?.toString();
    if (userId == null || userId.isEmpty) return;
    final suspended = customer['account_status'] == 'suspended';
    final nextStatus = suspended ? 'active' : 'suspended';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: Text(suspended ? 'إعادة تفعيل العميل؟' : 'إيقاف العميل مؤقتًا؟',
          style: const TextStyle(color: DughryColors.inkText)),
        content: Text(
          suspended
              ? 'سيتمكن العميل من استخدام حسابه مرة أخرى، مع الاحتفاظ ببياناته وطلباته.'
              : 'سيُمنع العميل من استخدام حسابه مؤقتًا، دون حذف الحساب أو الطلبات أو السجل.',
          style: const TextStyle(color: DughryColors.inkText)),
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
        if (index >= 0) {
          _customers[index] = {..._customers[index], 'account_status': nextStatus};
        }
      });
      // Reload from the server so an active/suspended filter is immediately respected.
      await _loadCustomers();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(suspended ? 'تمت إعادة تفعيل حساب العميل.' : 'تم إيقاف حساب العميل مؤقتًا.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تعذر تحديث حالة العميل: $error'),
      ));
    }
  }


  Future<void> _showCustomerDetails(Map<String, dynamic> customer) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession) return;
    final userId = customer['user_id']?.toString();
    if (userId == null || userId.isEmpty) return;

    List<Map<String, dynamic>> addresses = [];
    List<Map<String, dynamic>> orders = [];
    String? addressError;
    String? ordersError;
    String? photoUrl;
    try {
      final imagePath = customer['profile_image_path'] as String?;
      if (imagePath != null && imagePath.isNotEmpty) {
        photoUrl = await dughryAdminSupabase.storage
            .from('customer-profiles')
            .createSignedUrl(imagePath, 3600);
      }
    } catch (_) {
      photoUrl = null;
    }
    try {
      final rows = await dughryAdminSupabase
          .from('customer_addresses')
          .select('id,label,governorate_ar,center_ar,address_text,latitude,longitude,is_default,created_at')
          .eq('user_id', userId)
          .order('is_default', ascending: false)
          .order('created_at', ascending: false);
      addresses = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
    } catch (_) {
      addressError = 'العناوين غير متاحة لهذه الجلسة الإدارية أو تعذر تحميلها.';
    }
    try {
      final rows = await dughryAdminSupabase
          .from('customer_orders')
          .select('order_id,created_at,summary_text,total_amount,admin_approval_status,delivery_status,payment_status')
          .eq('customer_user_id', userId)
          .order('created_at', ascending: false)
          .limit(30);
      orders = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
    } catch (_) {
      ordersError = 'تعذر تحميل سجل الطلبات لهذا العميل.';
    }
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: DughryColors.beigeSurface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.of(dialogContext).size.height * 0.88,
          ),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                decoration: const BoxDecoration(
                  color: DughryColors.royalNavyDeep,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 27,
                      backgroundColor: DughryColors.beigeRaised,
                      backgroundImage: photoUrl == null ? null : NetworkImage(photoUrl),
                      child: photoUrl == null
                          ? const Icon(Icons.person_outline, color: DughryColors.inkText, size: 28)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        customer['full_name']?.toString().trim().isNotEmpty == true
                            ? customer['full_name'].toString()
                            : 'ملف العميل',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white, fontSize: 18,
                          fontWeight: FontWeight.w900, height: 1.3,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _customerDetailSection('البيانات الأساسية', [
                      _customerDetailLine('رقم الهاتف', customer['phone']),
                      _customerDetailLine('الدولة', customer['country_ar']),
                      _customerDetailLine('المحافظة', customer['governorate_ar']),
                      _customerDetailLine('المركز / المدينة', customer['center_ar']),
                      _customerDetailLine('مكان العمل', customer['workplace_text']),
                      _customerDetailLine(
                        'حالة الحساب',
                        customer['account_status'] == 'suspended' ? 'موقوف مؤقتًا' : 'نشط',
                      ),
                      _customerDetailLine('تاريخ التسجيل', customer['created_at']),
                      _customerDetailLine('آخر تحديث', customer['updated_at']),
                    ]),
                    const SizedBox(height: 12),
                    _customerDetailSection('العناوين المحفوظة', [
                      if (addressError != null)
                        Text(addressError, style: const TextStyle(
                          color: DughryColors.inkText, fontSize: 13, height: 1.5)),
                      if (addressError == null && addresses.isEmpty)
                        const Text('لا توجد عناوين محفوظة لهذا العميل.',
                          style: TextStyle(color: DughryColors.inkText, fontSize: 13)),
                      ...addresses.map((address) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(child: Text(
                                address['label']?.toString().isNotEmpty == true
                                    ? address['label'].toString() : 'عنوان محفوظ',
                                style: const TextStyle(
                                  color: DughryColors.royalNavyDeep,
                                  fontWeight: FontWeight.w900, fontSize: 14),
                              )),
                              if (address['is_default'] == true)
                                const Chip(
                                  label: Text('العنوان الافتراضي'),
                                  visualDensity: VisualDensity.compact,
                                ),
                            ]),
                            Text(
                              '${address['address_text'] ?? ''}\n${address['governorate_ar'] ?? ''} • ${address['center_ar'] ?? ''}',
                              style: const TextStyle(
                                color: DughryColors.inkText, fontSize: 13, height: 1.5),
                            ),
                            if (address['latitude'] != null && address['longitude'] != null)
                              Text(
                                'الإحداثيات: ${address['latitude']}, ${address['longitude']}',
                                style: const TextStyle(
                                  color: DughryColors.inkText, fontSize: 11),
                              ),
                          ],
                        ),
                      )),
                    ]),
                    const SizedBox(height: 12),
                    _customerDetailSection('سجل الطلبات (عرض فقط)', [
                      if (ordersError != null)
                        Text(ordersError, style: const TextStyle(
                          color: DughryColors.inkText, fontSize: 13, height: 1.5)),
                      if (ordersError == null && orders.isEmpty)
                        const Text('لا توجد طلبات مرتبطة بهذا الحساب.',
                          style: TextStyle(color: DughryColors.inkText, fontSize: 13)),
                      ...orders.map((order) => Container(
                        margin: const EdgeInsets.only(bottom: 9),
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: DughryColors.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('طلب ${order['order_id'] ?? ''}',
                              style: const TextStyle(
                                color: DughryColors.royalNavyDeep,
                                fontWeight: FontWeight.w900, fontSize: 13)),
                            const SizedBox(height: 4),
                            Text(
                              '${order['summary_text'] ?? 'طلب عميل'}\nالقيمة: ${order['total_amount'] ?? '—'} ج.م\nالحالة: ${order['admin_approval_status'] ?? '—'} • التسليم: ${order['delivery_status'] ?? '—'} • الدفع: ${order['payment_status'] ?? '—'}\nالتاريخ: ${order['created_at'] ?? '—'}',
                              style: const TextStyle(
                                color: DughryColors.inkText, fontSize: 12, height: 1.5),
                            ),
                          ],
                        ),
                      )),
                    ]),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('إغلاق الملف'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _customerDetailSection(String title, List<Widget> children) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: DughryColors.borderSubtle),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(
          color: DughryColors.royalNavyDeep,
          fontSize: 15, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );

  Widget _customerDetailLine(String label, dynamic value) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(label, style: const TextStyle(
            color: DughryColors.inkText, fontSize: 12, fontWeight: FontWeight.w800)),
        ),
        Expanded(child: Text(
          value == null || value.toString().trim().isEmpty ? 'غير مسجل' : value.toString(),
          style: const TextStyle(
            color: DughryColors.inkText, fontSize: 13, height: 1.4),
        )),
      ],
    ),
  );

  @override
  void dispose() {
    DughryNotificationStore.items.removeListener(_handleAdminNotificationsChanged);
    _areaSearchController.dispose();
    _customerSearchController.dispose();
    _providerSearchController.dispose();
    super.dispose();
  }

  Future<void> _showCategoryEditor([DughryCategoryItem? category]) async {
    final titleController = TextEditingController(text: category?.titleAr ?? '');
    final groupController = TextEditingController(text: category?.groupType ?? 'عام');
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: Text(category == null ? 'إضافة قسم جديد' : 'تعديل القسم',
          style: const TextStyle(color: DughryColors.inkText)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleController, autofocus: true,
              style: const TextStyle(color: DughryColors.inkText),
              decoration: const InputDecoration(labelText: 'اسم القسم')),
            TextField(controller: groupController,
              style: const TextStyle(color: DughryColors.inkText),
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
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('حذف القسم؟', style: TextStyle(color: DughryColors.inkText)),
        content: Text('سيتم حذف قسم "${category.titleAr}" من قائمة الأقسام.',
          style: const TextStyle(color: DughryColors.inkText)),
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
  Widget _transportDocumentPreview(String title, String? path, {bool privateDocument = true}) {
    if (path == null || path.isEmpty) return const SizedBox.shrink();
    final Future<String> urlFuture = privateDocument
        ? dughryAdminSupabase.storage.from('provider-documents').createSignedUrl(path, 180)
        : Future<String>.value(dughrySupabase.storage.from('provider-profiles').getPublicUrl(path));
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _applicantInfo(title, 'مرفق'),
        FutureBuilder<String>(
          future: urlFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return const Text('تعذر فتح المستند', style: TextStyle(color: DughryColors.inkText));
            }
            return ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(snapshot.data!, height: 150, width: double.infinity, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Text('تعذر عرض الملف المرفق', style: TextStyle(color: DughryColors.inkText)),
              ),
            );
          },
        ),
      ]),
    );
  }

  Future<void> _showProviderDetails(RegistrationRequestRecord record) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession ||
        dughryAdminSupabase.auth.currentUser == null ||
        !record.role.isProvider) {
      return;
    }

    List<Map<String, dynamic>> catalogItems = [];
    String? catalogError;
    var loadingCatalog = true;
    try {
      final rows = await dughryAdminSupabase
          .from('provider_catalog_items')
          .select('id,name,price,unit_label,status,description,image_url,created_at')
          .eq('provider_id', record.id)
          .order('created_at', ascending: false);
      catalogItems = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
      loadingCatalog = false;
    } catch (error) {
      loadingCatalog = false;
      catalogError = 'تعذر قراءة كتالوج مقدم الخدمة بصلاحيات الإدارة: $error';
    }
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: DughryColors.beigeSurface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.of(dialogContext).size.height * .82,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(record.fullName,
                  style: const TextStyle(
                    color: DughryColors.royalNavyDeep,
                    fontSize: 18,
                    fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                _applicantInfo('نوع الحساب', record.role.labelAr),
                _applicantInfo('رقم الهاتف', record.phone),
                _applicantInfo('المحافظة', record.governorateAr),
                _applicantInfo('المركز / العنوان', record.addressOrCenter),
                _applicantInfo('النشاط / التخصص المسجل', record.primaryDetail),
                _applicantInfo('تفاصيل إضافية مسجلة', record.secondaryDetail),
                _applicantInfo('حالة الحساب', record.status.toString().split('.').last),
                _applicantInfo('تاريخ التسجيل', record.createdAt.toString()),
                _applicantInfo('العقد', record.acceptedContract ? 'موافق عليه' : 'غير مكتمل'),
                _applicantInfo('إصدار العقد', record.contractVersion ?? 'غير محدد'),
                _applicantInfo('تاريخ الموافقة', record.acceptedAt?.toString() ?? 'غير مسجل'),
                _applicantInfo('نص الاتفاقية حسب الإصدار المسجل', DughryProviderContract.textForVersion(record.contractVersion) ?? 'لا توجد نسخة معروفة لهذا الإصدار في سجل الاتفاقيات الحالي.'),
                const Divider(color: DughryColors.borderSubtle, height: 24),
                const Text('الخدمات / المنتجات والأسعار المسجلة',
                  style: TextStyle(
                    color: DughryColors.royalNavyDeep,
                    fontSize: 14,
                    fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (loadingCatalog)
                  const Center(child: Padding(
                    padding: EdgeInsets.all(14),
                    child: CircularProgressIndicator())),
                if (catalogError != null)
                  Text(catalogError!,
                    style: const TextStyle(color: DughryColors.crimsonRed, fontSize: 12)),
                if (!loadingCatalog && catalogError == null && catalogItems.isEmpty)
                  const Text('لم يحدد مقدم الخدمة خدمات أو أسعارًا بعد.',
                    style: TextStyle(color: DughryColors.inkText, fontSize: 12)),
                ...catalogItems.map((item) {
                  final price = item['price'];
                  final priceText = price == null ? 'السعر غير محدد' : '${price} ج.م';
                  final unit = item['unit_label']?.toString().trim() ?? '';
                  final description = item['description']?.toString().trim() ?? '';
                  final status = item['status']?.toString() ?? 'غير محدد';
                  return Card(
                    color: Colors.white,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item['name']?.toString() ?? 'خدمة بدون اسم',
                            style: const TextStyle(
                              color: DughryColors.royalNavyDeep,
                              fontWeight: FontWeight.w900)),
                          const SizedBox(height: 4),
                          Text('$priceText${unit.isEmpty ? '' : ' • $unit'}',
                            style: const TextStyle(
                              color: DughryColors.inkText,
                              fontWeight: FontWeight.w800)),
                          Text('الحالة: $status',
                            style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                          if (description.isNotEmpty)
                            Text(description,
                              style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('إغلاق الملف')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _reviewApplicant(RegistrationRequestRecord record) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مراجعة طلبات الانضمام تحتاج جلسة مدير حقيقية متصلة بالخادم.')),
      );
      return;
    }

    try {
      await DughryPortalStore.refreshRemoteRequests();
      final initialRow = await dughryAdminSupabase
          .from('registration_requests')
          .select('id,role,provider_type,status,accepted_contract,contract_version,accepted_at')
          .eq('id', record.id)
          .maybeSingle();
      if (initialRow == null || initialRow['status'] != 'pendingAdmin') {
        await _loadRemoteRequests();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('طلب الانضمام لم يعد معلقًا. تم تحديث القائمة.')),
        );
        return;
      }

      final roleName = (initialRow['provider_type'] as String?)?.trim().isNotEmpty == true
          ? initialRow['provider_type'] as String
          : initialRow['role'] as String? ?? '';
      final role = UserRoleType.values.firstWhere(
        (value) => value.name == roleName,
        orElse: () => UserRoleType.customer,
      );
      if (!role.isProvider) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('هذا الطلب خارج إدارة مقدمي الخدمات العامة.')),
        );
        return;
      }

      final freshRecords = DughryPortalStore.records
          .where((item) => item.id == record.id)
          .toList();
      if (freshRecords.isEmpty ||
          freshRecords.first.status != RegistrationStatus.pendingAdmin ||
          freshRecords.first.role != role) {
        await _loadRemoteRequests();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('بيانات الطلب تغيرت. تم تحديث القائمة قبل المراجعة.')),
        );
        return;
      }
      final applicant = freshRecords.first;
      final contractVersion = initialRow['contract_version']?.toString().trim() ?? '';
      final acceptedAt = initialRow['accepted_at'];
      final canApprove = initialRow['accepted_contract'] == true &&
          contractVersion.isNotEmpty && acceptedAt != null;
      final acceptedContractText =
          DughryProviderContract.textForVersion(contractVersion);
      final imagePath = applicant.profileImagePath;
      final hasLocalImage = imagePath != null && File(imagePath).existsSync();
      final hasImage = imagePath != null && imagePath.isNotEmpty;
      final transport = applicant.transportDetails;
      final documents = Map<String, dynamic>.from(transport['documents'] as Map? ?? const {});
      final vehiclePhotos = List<String>.from(transport['vehicle_photo_paths'] as List? ?? const []);
      final decision = await showDialog<RegistrationStatus>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: Text(applicant.fullName, style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasImage)
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: hasLocalImage
                          ? Image.file(File(imagePath!), width: 112, height: 112, fit: BoxFit.cover)
                          : Image.network(
                              dughrySupabase.storage.from('provider-profiles').getPublicUrl(imagePath!),
                              width: 112, height: 112, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(Icons.person, color: DughryColors.inkText, size: 42),
                            ),
                    ),
                  ),
                if (hasImage) const SizedBox(height: 12),
                _applicantInfo('نوع الحساب', applicant.role.labelAr),
                _applicantInfo('رقم الهاتف', applicant.phone),
                _applicantInfo('المحافظة', applicant.governorateAr),
                _applicantInfo('المركز / العنوان', applicant.addressOrCenter),
                _applicantInfo('النشاط / التخصص', applicant.primaryDetail),
                _applicantInfo('التفاصيل الإضافية', applicant.secondaryDetail),
                if (applicant.role == UserRoleType.transportProvider) ...[
                  const Divider(color: DughryColors.borderSubtle),
                  _applicantInfo('نوع المركبة', transport['vehicle_type'] as String? ?? ''),
                  _applicantInfo('الشركة والموديل', '${transport['make'] ?? ''} ${transport['model'] ?? ''}'),
                  _applicantInfo('سنة الصنع واللون', '${transport['year'] ?? ''} - ${transport['color'] ?? ''}'),
                  _applicantInfo('رقم اللوحة (للإدارة فقط)', transport['plate_number'] as String? ?? ''),
                  _applicantInfo('عدد الركاب', transport['passenger_capacity'] as String? ?? ''),
                  _applicantInfo('الحمولة', transport['cargo_capacity'] as String? ?? ''),
                  _applicantInfo('الخدمات', (transport['services'] as List? ?? const []).join('، ')),
                  _applicantInfo('السعر المبدئي', transport['starting_price'] as String? ?? ''),
                  _applicantInfo('مناطق العمل', transport['service_areas'] as String? ?? ''),
                  _applicantInfo('مواعيد التوافر', transport['availability'] as String? ?? ''),
                  const SizedBox(height: 8),
                  const Text('صور المركبة', style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w800)),
                  ...vehiclePhotos.map((path) => _transportDocumentPreview('صورة المركبة', path, privateDocument: false)),
                  const SizedBox(height: 8),
                  const Text('مستندات الرخص - للإدارة وصاحب الحساب فقط', style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w800)),
                  _transportDocumentPreview('رخصة القيادة - الوجه الأمامي', documents['driver_license_front'] as String?),
                  _transportDocumentPreview('رخصة القيادة - الوجه الخلفي', documents['driver_license_back'] as String?),
                  _transportDocumentPreview('رخصة المركبة - الوجه الأمامي', documents['vehicle_license_front'] as String?),
                  _transportDocumentPreview('رخصة المركبة - الوجه الخلفي', documents['vehicle_license_back'] as String?),
                  _applicantInfo('انتهاء رخصة القيادة', documents['driver_license_expiry'] as String? ?? ''),
                  _applicantInfo('انتهاء رخصة المركبة', documents['vehicle_license_expiry'] as String? ?? ''),
                ],
                _applicantInfo('تاريخ التقديم', applicant.createdAt.toString()),
                _applicantInfo('العقد', applicant.acceptedContract ? 'موافق عليه' : 'لم تتم الموافقة'),
                _applicantInfo('إصدار العقد', applicant.contractVersion ?? 'غير محدد'),
                _applicantInfo('فترة السماح', '${applicant.gracePeriodDays} يوم'),
                _applicantInfo('تاريخ الموافقة', applicant.acceptedAt?.toString() ?? 'غير مسجل'),
                _applicantInfo('نص الاتفاقية حسب الإصدار المسجل', acceptedContractText ?? 'لا توجد نسخة معروفة لهذا الإصدار في سجل الاتفاقيات الحالي.'),
                if (!hasImage && imagePath != null)
                  const Text('تعذر عرض الصورة المرفوعة من هذا الجهاز.', style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق')),
            if (DughryPortalStore.isAdminAuthenticated &&
                !DughryPortalStore.isAdminPreviewSession) ...[
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, RegistrationStatus.rejected),
                child: const Text('رفض', style: TextStyle(color: Colors.redAccent)),
              ),
              FilledButton(
                onPressed: canApprove
                    ? () => Navigator.pop(dialogContext, RegistrationStatus.active)
                    : null,
                child: const Text('اعتماد'),
              ),
              if (!canApprove)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'لا يمكن الاعتماد قبل تسجيل موافقة العقد وإصداره وتاريخ الموافقة.',
                    style: TextStyle(color: DughryColors.inkText, fontSize: 11),
                  ),
                ),
            ] else
              const Padding(
                padding: EdgeInsets.only(left: 8, right: 8, bottom: 8),
                child: Text(
                  'المعاينة للعرض فقط؛ يلزم تسجيل دخول إداري موثّق لاتخاذ قرار.',
                  style: TextStyle(color: DughryColors.inkText, fontSize: 11),
                ),
              ),
          ],
        ),
      );
      if (decision == null || !mounted) return;

      // Revalidate identity, provider scope, contract metadata, and pending status
      // immediately before the compare-and-set write.
      if (!DughryPortalStore.isAdminAuthenticated ||
          DughryPortalStore.isAdminPreviewSession) {
        throw StateError('انتهت جلسة المدير. سجل الدخول مرة أخرى قبل حفظ القرار.');
      }
      final currentRow = await dughryAdminSupabase
          .from('registration_requests')
          .select('id,role,provider_type,status,accepted_contract,contract_version,accepted_at')
          .eq('id', applicant.id)
          .maybeSingle();
      if (currentRow == null || currentRow['status'] != 'pendingAdmin') {
        await _loadRemoteRequests();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت مراجعة الطلب أو تغييره بالفعل. تم تحديث القائمة دون تكرار القرار.')),
        );
        return;
      }
      final currentRoleName = (currentRow['provider_type'] as String?)?.trim().isNotEmpty == true
          ? currentRow['provider_type'] as String
          : currentRow['role'] as String? ?? '';
      final currentRole = UserRoleType.values.firstWhere(
        (value) => value.name == currentRoleName,
        orElse: () => UserRoleType.customer,
      );
      if (!currentRole.isProvider ||
          currentRow['role'] != initialRow['role'] ||
          currentRow['provider_type'] != initialRow['provider_type']) {
        throw StateError('تغير نوع الحساب أو أصبح خارج نطاق هذه الإدارة.');
      }
      if (decision == RegistrationStatus.active &&
          (currentRow['accepted_contract'] != true ||
           (currentRow['contract_version']?.toString().trim().isNotEmpty ?? false) == false ||
           currentRow['accepted_at'] == null ||
           currentRow['contract_version'] != initialRow['contract_version'] ||
           currentRow['accepted_at'] != initialRow['accepted_at'])) {
        throw StateError('بيانات موافقة العقد تغيرت. أعد فتح الطلب وتحقق منها.');
      }

      var updateQuery = dughryAdminSupabase
          .from('registration_requests')
          .update({'status': decision.name})
          .eq('id', applicant.id)
          .eq('status', 'pendingAdmin')
          .eq('role', currentRow['role']);
      if (currentRow['provider_type'] == null) {
        updateQuery = updateQuery.isFilter('provider_type', null);
      } else {
        updateQuery = updateQuery.eq('provider_type', currentRow['provider_type']);
      }
      if (decision == RegistrationStatus.active) {
        updateQuery = updateQuery
            .eq('accepted_contract', true)
            .eq('contract_version', currentRow['contract_version'])
            .eq('accepted_at', currentRow['accepted_at']);
      }
      final changed = await updateQuery.select('id');
      if ((changed as List).isEmpty) {
        await _loadRemoteRequests();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الطلب اتغير أثناء المراجعة. تم تحديث القائمة دون تكرار القرار.')),
        );
        return;
      }
      await DughryPortalStore.refreshRemoteRequests();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(decision == RegistrationStatus.active
              ? 'تم اعتماد مقدم الخدمة وتحديث القائمة من الخادم.'
              : 'تم رفض طلب الانضمام وتحديث القائمة من الخادم.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ قرار المراجعة: $error')),
        );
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
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('إعلانات السوق المعلقة',
            style: TextStyle(color: DughryColors.inkText)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: pending.length,
            separatorBuilder: (_, __) => const Divider(color: DughryColors.beigeRaised),
            itemBuilder: (context, index) {
              final item = pending[index];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.title,
                    style: const TextStyle(color: DughryColors.inkText)),
                subtitle: Text(
                  '${item.sellerName} • ${item.governorateAr} • ${item.price.toStringAsFixed(0)} ج.م',
                  style: const TextStyle(color: DughryColors.inkText),
                ),
                trailing: const Icon(Icons.chevron_left,
                    color: DughryColors.inkText),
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
    String? proofUrl;
    try {
      proofUrl = await DughryMarketplaceStore.paymentProofSignedUrl(item.paymentProofPath);
    } catch (_) {
      proofUrl = null;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: Text(item.title,
            style: const TextStyle(color: DughryColors.inkText)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _applicantInfo('الوصف', item.description),
              _applicantInfo('صاحب الإعلان', item.sellerName),
              _applicantInfo('المحافظة', item.governorateAr),
              _applicantInfo('السعر', '${item.price.toStringAsFixed(0)} ج.م'),
              _applicantInfo('رسوم الإعلان', '${item.paymentFeeAmount.toStringAsFixed(0)} ج.م'),
              _applicantInfo('حالة التحويل', item.paymentStatus == 'verified' ? 'تم التحقق' : item.paymentStatus == 'rejected' ? 'مرفوض' : 'بانتظار التحقق'),
              if (proofUrl != null) ...[
                const SizedBox(height: 8),
                const Text('إثبات التحويل (خاص بالإدارة)', style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(proofUrl, height: 220, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Text('تعذر عرض صورة الإثبات.'))),
              ] else
                const Text('لم نتمكن من تحميل إثبات التحويل. لا تعتمد الإعلان قبل التحقق منه.', style: TextStyle(color: DughryColors.crimsonRed, fontSize: 11)),
              const Text(
                'رقم هاتف البائع غير متاح في شاشة المراجعة الحالية.',
                style: TextStyle(color: DughryColors.inkText, fontSize: 11),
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
            onPressed: proofUrl == null ? null : () async {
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

  Future<void> _showMarketplaceAdminOverview() async {
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('إدارة السوق المفتوح تحتاج جلسة مدير موثقة متصلة بالخادم.'),
      ));
      return;
    }
    try {
      await DughryMarketplaceStore.refreshRemoteAdminListings();
      final requests = await dughryAdminSupabase
          .from('marketplace_purchase_requests')
          .select('id,listing_id,buyer_user_id,seller_user_id,status,created_at')
          .order('created_at', ascending: false).limit(40);
      final messages = await dughryAdminSupabase
          .from('marketplace_messages')
          .select('id,request_id,sender_user_id,body,created_at')
          .order('created_at', ascending: false).limit(30);
      final reports = await dughryAdminSupabase
          .from('marketplace_reports')
          .select('id,listing_id,reporter_user_id,reason,status,created_at')
          .order('created_at', ascending: false).limit(40);
      final feeLedgerRows = await dughryAdminSupabase
          .from('marketplace_fee_ledger')
          .select('listing_id,seller_name,amount,verified_at')
          .order('verified_at', ascending: false);
      final feeLedger = (feeLedgerRows as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      final verifiedFees = feeLedger.fold<double>(0,
          (sum, row) => sum + ((row['amount'] as num?)?.toDouble() ?? 0));
      final pendingFees = DughryMarketplaceStore.listings
          .where((item) => item.paymentStatus == 'pending')
          .fold<double>(0, (sum, item) => sum + item.paymentFeeAmount);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: const Text('إدارة سوق دوجري المفتوح',
              style: TextStyle(color: DughryColors.inkText)),
          content: SizedBox(
            width: double.maxFinite,
            height: 520,
            child: ListView(children: [
              Text('الإعلانات: ${DughryMarketplaceStore.listings.length} • رسوم تم التحقق منها: ${verifiedFees.toStringAsFixed(0)} ج.م • رسوم بانتظار المراجعة: ${pendingFees.toStringAsFixed(0)} ج.م',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
              const Divider(),
              Text('دفتر رسوم السوق المفتوح — إجمالي المقبوض: ${verifiedFees.toStringAsFixed(0)} ج.م',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              if (feeLedger.isEmpty)
                const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد رسوم معتمدة مسجلة بعد.', style: TextStyle(color: DughryColors.inkText))),
              ...feeLedger.map((entry) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${entry['seller_name'] ?? 'صاحب إعلان'} • ${((entry['amount'] as num?)?.toDouble() ?? 0).toStringAsFixed(0)} ج.م',
                    style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                subtitle: Text('الإعلان: ${entry['listing_id']} • ${entry['verified_at'] ?? ''}',
                    style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
              )),
              const Divider(),
              const Text('الإعلانات وحالاتها', style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              ...DughryMarketplaceStore.listings.map((item) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.title, style: const TextStyle(color: DughryColors.inkText)),
                subtitle: Text('${item.status.labelAr} • التحويل: ${item.paymentStatus == 'verified' ? 'تم التحقق' : item.paymentStatus == 'rejected' ? 'مرفوض' : 'معلق'}',
                    style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                trailing: item.status == MarketListingStatus.approved
                    ? TextButton(onPressed: () async {
                        await DughryMarketplaceStore.setStatus(item.id, MarketListingStatus.suspended);
                      }, child: const Text('إخفاء'))
                    : item.status == MarketListingStatus.suspended && item.paymentStatus == 'verified'
                        ? TextButton(onPressed: () async {
                            await DughryMarketplaceStore.setStatus(item.id, MarketListingStatus.approved);
                          }, child: const Text('إعادة عرض'))
                        : null,
              )),
              const Divider(),
              Text('طلبات الشراء (${(requests as List).length})',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              ...(requests as List).map((row) {
                final request = Map<String, dynamic>.from(row as Map);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('إعلان: ${request['listing_id']}', style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                  subtitle: Text('الحالة: ${request['status']} • رقم الطلب: ${request['id']}', style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
                );
              }),
              const Divider(),
              Text('آخر الرسائل (${(messages as List).length})',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              ...(messages as List).map((row) {
                final message = Map<String, dynamic>.from(row as Map);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(message['body']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                  subtitle: Text('طلب: ${message['request_id']} • مرسل: ${message['sender_user_id']}',
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
                );
              }),
              const Divider(),
              Text('البلاغات (${(reports as List).length})',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              ...(reports as List).map((row) {
                final report = Map<String, dynamic>.from(row as Map);
                final resolved = report['status'] == 'resolved';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(report['reason']?.toString() ?? '', style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                  subtitle: Text('الإعلان: ${report['listing_id']} • الحالة: ${report['status']}',
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
                  trailing: resolved ? const Icon(Icons.check_circle, color: DughryColors.goldBright)
                      : TextButton(onPressed: () async {
                          await dughryAdminSupabase.from('marketplace_reports')
                              .update({'status': 'resolved', 'reviewed_at': DateTime.now().toUtc().toIso8601String()})
                              .eq('id', report['id']);
                        }, child: const Text('تمت المراجعة')),
                );
              }),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إغلاق'))],
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحميل إدارة السوق المفتوح: $error')),
      );
    }
  }

  Future<void> _reviewProviderProfileChange(Map<String, dynamic> request) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مراجعة طلبات التعديل تحتاج جلسة مدير حقيقية متصلة بالخادم.')),
      );
      return;
    }

    final requestId = request['id']?.toString() ?? '';
    final providerRequestId = request['provider_request_id']?.toString() ?? '';
    if (requestId.isEmpty || providerRequestId.isEmpty) return;

    try {
      // Refresh the provider record and re-read the request: a card may be stale.
      await DughryPortalStore.refreshRemoteRequests();
      final freshRequest = await dughryAdminSupabase
          .from('provider_profile_change_requests')
          .select('id,provider_request_id,provider_user_id,requested_changes,status,submitted_at')
          .eq('id', requestId)
          .maybeSingle();
      if (freshRequest == null || freshRequest['status'] != 'pending' ||
          freshRequest['provider_request_id']?.toString() != providerRequestId) {
        await _loadRemoteRequests();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت مراجعة هذا الطلب بالفعل أو لم يعد متاحًا. تم تحديث القائمة.')),
        );
        return;
      }

      final providerRows = DughryPortalStore.records
          .where((record) => record.id == providerRequestId)
          .toList();
      if (providerRows.isEmpty ||
          !providerRows.first.role.isProvider) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('طلب التعديل ده خارج إدارة مقدمي الخدمات العامة.')),
        );
        return;
      }
      final providerRow = await dughryAdminSupabase
          .from('registration_requests')
          .select('id,role,provider_type,status,full_name,phone,email,governorate_ar,address_or_center,primary_detail,secondary_detail,profile_image_path,business_image_path')
          .eq('id', providerRequestId)
          .maybeSingle();
      if (providerRow == null ||
          !providerRows.first.role.isProvider) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر التحقق من مقدم الخدمة أو أنه خارج نطاق هذه الإدارة.')),
        );
        return;
      }

      final changes = Map<String, dynamic>.from(
          freshRequest['requested_changes'] as Map? ?? const {});
      final rejectionController = TextEditingController();
      String displayValue(dynamic value) {
        final text = value?.toString().trim() ?? '';
        return text.isEmpty ? 'غير محدد' : text;
      }
      Widget compareField(String label, String key, {bool image = false}) {
        if (!changes.containsKey(key)) return const SizedBox.shrink();
        final current = image
            ? ((providerRow[key] as String?)?.isNotEmpty ?? false
                ? 'توجد صورة محفوظة حاليًا' : 'لا توجد صورة محفوظة')
            : displayValue(providerRow[key]);
        final requested = image
            ? ((changes[key] as String?)?.isNotEmpty ?? false
                ? 'تم إرفاق صورة جديدة' : 'إزالة / عدم إرفاق صورة')
            : displayValue(changes[key]);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: DughryColors.goldBright.withValues(alpha: 0.35)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(
                color: DughryColors.inkText, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text('الحالي: $current',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
              Text('المطلوب: $requested',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
            ]),
          ),
        );
      }

      final decision = await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            backgroundColor: DughryColors.beigeSurface,
            title: const Text('مراجعة تعديل بيانات مقدم الخدمة',
              style: TextStyle(color: DughryColors.inkText)),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min, children: [
                  Text('مقدم الخدمة: ${providerRows.first.fullName}',
                    style: const TextStyle(color: DughryColors.inkText,
                      fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  compareField('الاسم الشخصي', 'full_name'),
                  compareField('رقم الهاتف', 'phone'),
                  compareField('البريد الإلكتروني (للعرض فقط)', 'email'),
                  compareField('المحافظة', 'governorate_ar'),
                  compareField('العنوان / المركز', 'address_or_center'),
                  compareField('التصنيف / التخصص', 'primary_detail'),
                  compareField('تفاصيل النشاط', 'secondary_detail'),
                  compareField('الصورة الشخصية', 'profile_image_path', image: true),
                  compareField('صورة / شعار النشاط', 'business_image_path', image: true),
                  if ((changes['profile_image_path'] as String?)?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 4),
                    ClipRRect(borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        dughrySupabase.storage.from('provider-profiles')
                            .getPublicUrl(changes['profile_image_path'] as String),
                        height: 110, width: double.infinity, fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Text(
                          'تعذر تحميل الصورة الشخصية الجديدة',
                          style: TextStyle(color: DughryColors.inkText)),
                      )),
                  ],
                  if ((changes['business_image_path'] as String?)?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 8),
                    ClipRRect(borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        dughrySupabase.storage.from('provider-profiles')
                            .getPublicUrl(changes['business_image_path'] as String),
                        height: 110, width: double.infinity, fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Text(
                          'تعذر تحميل شعار النشاط الجديد',
                          style: TextStyle(color: DughryColors.inkText)),
                      )),
                  ],
                  const SizedBox(height: 10),
                  const Text(
                    'الاعتماد متوقف مؤقتًا حتى تجهيز حفظ ذري يحدّث بيانات مقدم الخدمة وقرار الطلب معًا دون احتمال حفظ جزئي.',
                    style: TextStyle(color: DughryColors.inkText, fontSize: 12)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: rejectionController,
                    minLines: 2,
                    maxLines: 4,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'سبب الرفض (مطلوب عند الرفض)',
                      hintText: 'اكتب سببًا واضحًا لمقدم الخدمة',
                      filled: true, fillColor: Colors.white,
                    ),
                  ),
                ]),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'cancel'),
                child: const Text('إغلاق')),
              TextButton(
                onPressed: rejectionController.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(dialogContext, 'reject'),
                child: const Text('رفض التعديل')),
              FilledButton(
                onPressed: null,
                child: const Text('الاعتماد بعد تأمين الحفظ')),
            ],
          ),
        ),
      );
      final rejectionReason = rejectionController.text.trim();
      rejectionController.dispose();
      if (decision != 'reject' || !mounted) return;
      if (rejectionReason.isEmpty) return;

      // Re-check the live admin identity at the write boundary after the dialog.
      if (!DughryPortalStore.isAdminAuthenticated ||
          DughryPortalStore.isAdminPreviewSession) {
        throw StateError('انتهت جلسة المدير. سجل الدخول مرة أخرى قبل حفظ القرار.');
      }
      // Rejection changes one row only; the pending predicate prevents stale/double review.
      final updated = await dughryAdminSupabase
          .from('provider_profile_change_requests')
          .update({
            'status': 'rejected',
            'rejection_reason': rejectionReason,
            'reviewed_at': DateTime.now().toUtc().toIso8601String(),
            'reviewed_by': dughryAdminSupabase.auth.currentUser?.id,
          })
          .eq('id', requestId)
          .eq('provider_request_id', providerRequestId)
          .eq('status', 'pending')
          .select('id');
      if ((updated as List).isEmpty) {
        await _loadRemoteRequests();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الطلب اتراجع أو اتغير بالفعل. تم تحديث القائمة دون تكرار القرار.')),
        );
        return;
      }
      await _loadRemoteRequests();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم رفض طلب التعديل وحفظ سبب الرفض.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ قرار المراجعة: $error')),
      );
    }
  }

  Future<void> _showPendingApplicantsDialog() async {
    final pending = DughryPortalStore.records
        .where((record) =>
            record.status == RegistrationStatus.pendingAdmin &&
            record.role.isProvider)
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
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('طلبات الانضمام المعلقة',
            style: TextStyle(color: DughryColors.inkText)),
        content: SizedBox(
          width: double.maxFinite,
          height: 320,
          child: ListView(
            children: pending.map((record) => ListTile(
              title: Text(record.fullName,
                  style: const TextStyle(color: DughryColors.inkText)),
              subtitle: Text(
                '${record.role.labelAr} • ${record.phone}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 11),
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
        SelectableText(value.isEmpty ? 'غير مسجل' : value, style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
      ],
    ),
  );

  Future<void> _deleteOrder(DughryOrderRecord order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('حذف الطلب؟',
          style: TextStyle(color: DughryColors.inkText)),
        content: Text('سيتم حذف الطلب ${order.orderId} وتفاصيل المنتجات التابعة له نهائيًا.',
          style: const TextStyle(color: DughryColors.inkText)),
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

  bool _isRestaurantOrder(DughryOrderRecord order) =>
      _restaurantOrderIds.contains(order.orderId);

  Future<List<Map<String, dynamic>>> _loadRestaurantOrderEvents(String orderId) async {
    final rows = await dughryAdminSupabase
        .from('customer_order_events')
        .select('event_type,actor_role,note,created_at')
        .eq('order_id', orderId)
        .order('created_at', ascending: true);
    return (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  String _restaurantEventLabel(String event) {
    const labels = {
      'order_created': 'تم إنشاء الطلب',
      'provider_confirmation_changed': 'تحديث قبول مؤدي الخدمة',
      'preparation_status_changed': 'تحديث حالة التجهيز',
      'delivery_status_changed': 'تحديث حالة التوصيل',
      'customer_order_received': 'تأكيد استلام العميل',
      'customer_payment_update_authorized': 'تأكيد دفع العميل',
      'payment_status_changed': 'تحديث حالة الدفع',
      'commission_updated': 'تحديث العمولة',
      'provider_assigned': 'تعيين المطعم للطلب',
      'admin_approval_changed': 'تحديث مراجعة الإدارة',
    };
    return labels[event] ?? event;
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


  Future<void> _updateProviderAccountStatus(
    RegistrationRequestRecord record,
    RegistrationStatus nextStatus,
  ) async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession ||
        !record.role.isProvider ||
        _providerStatusUpdatingIds.contains(record.id)) {
      return;
    }
    final activating = nextStatus == RegistrationStatus.active;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: Text(activating ? 'إعادة تفعيل مقدم الخدمة؟' : 'إيقاف مقدم الخدمة؟',
          style: const TextStyle(color: DughryColors.inkText)),
        content: Text(
          activating
              ? 'سيعود الحساب للعمل والظهور وفق قواعد دليل مقدمي الخدمات.'
              : 'سيتم إيقاف الحساب مؤقتًا وإخفاؤه من الدليل، مع الاحتفاظ ببياناته وسجلاته.',
          style: const TextStyle(color: DughryColors.inkText)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(activating ? 'تأكيد التفعيل' : 'تأكيد الإيقاف')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _providerStatusUpdatingIds.add(record.id));
    try {
      final changed = await dughryAdminSupabase
          .from('registration_requests')
          .update({'status': nextStatus.name})
          .eq('id', record.id)
          .eq('status', record.status.name)
          .select('id');
      if ((changed as List).isEmpty) {
        throw StateError('حالة الحساب تغيرت بالفعل. حدّث الدليل وحاول مرة أخرى.');
      }
      await DughryPortalStore.refreshRemoteRequests();
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(activating
            ? 'تمت إعادة تفعيل مقدم الخدمة وتحديث القائمة من الخادم.'
            : 'تم إيقاف مقدم الخدمة وتحديث القائمة من الخادم.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تعذر تحديث حالة مقدم الخدمة: $error'),
      ));
    } finally {
      if (mounted) setState(() => _providerStatusUpdatingIds.remove(record.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final records = DughryPortalStore.records;
    final pending = records.where((r) => r.status == RegistrationStatus.pendingAdmin).toList();
    // All service-provider roles, including transport drivers, are reviewed
    // and managed here. Transport & Mobility retains its separate trip and
    // financial workflows; this directory handles provider onboarding/status.
    final managedProviders = records
        .where((record) => record.role.isProvider)
        .toList();
    final pendingProviders = managedProviders
        .where((record) => record.status == RegistrationStatus.pendingAdmin)
        .where((record) => _providerRoleFilter != 'restaurantOwner' ||
            record.role == UserRoleType.restaurantOwner)
        .toList();
    final providersCount = managedProviders.length;
    final technicians = managedProviders
        .where((record) => record.role == UserRoleType.technician).length;
    final doctors = managedProviders
        .where((record) => record.role == UserRoleType.doctor).length;
    final drivers = managedProviders
        .where((record) => record.role == UserRoleType.transportProvider).length;
    final merchants = managedProviders.where((record) =>
        record.role != UserRoleType.doctor &&
        record.role != UserRoleType.technician &&
        record.role != UserRoleType.transportProvider).length;
    final pendingListings = DughryMarketplaceStore.listings
        .where((item) => item.status == MarketListingStatus.pending).toList();
    final managedListings = DughryMarketplaceStore.listings
        .where((item) => item.status == MarketListingStatus.approved ||
            item.status == MarketListingStatus.suspended ||
            item.status == MarketListingStatus.sold)
        .toList();
    final orders = DughryAppStateStore.orders;
    final restaurantOrders = orders.where((order) => _restaurantOrderIds.contains(order.orderId)).toList();
    final visibleOrders = _selectedAdminSection == 'restaurants' ? restaurantOrders : orders;
    final restaurantSalesTotal = restaurantOrders.fold<double>(0, (sum, order) => sum + order.totalAmount);
    final restaurantCommissionTotal = restaurantOrders.fold<double>(0, (sum, order) => sum + order.commissionAmount);
    final confirmedCommission = orders
        .where((order) => order.deliveryStatus == 'delivered' && order.paymentStatus == 'confirmed')
        .fold<double>(0, (sum, order) => sum + order.commissionAmount);
    final pendingCommission = orders
        .where((order) => order.paymentStatus != 'confirmed' &&
            (order.adminApprovalStatus == 'approved' || _restaurantOrderIds.contains(order.orderId)))
        .fold<double>(0, (sum, order) => sum + order.commissionAmount);
    final centers = DughryLocationStore.areasForGovernorate(_areaGovId);
    final query = _areaSearchController.text.trim();
    final filteredCenters = query.isEmpty
        ? centers
        : centers.where((center) => center.contains(query)).toList();

    // Keep the complete administration workspace on the approved navy-and-gold
    // palette. This is presentation-only: no admin actions or data flow change.
    return Theme(
      data: DughryColors.unifiedPageTheme,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              DughryColors.skyBackgroundSoft,
              DughryColors.skyBackground,
            ],
          ),
        ),
        child: SafeArea(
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
                      style: TextStyle(color: DughryColors.inkText,
                        fontSize: 18, fontWeight: FontWeight.w900)),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onLogout,
                    icon: const Icon(Icons.logout_rounded, color: DughryColors.inkText, size: 18),
                    label: const Text('تسجيل الخروج',
                      style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DughryColors.inkText,
                      backgroundColor: DughryColors.beigeRaised,
                      side: BorderSide(color: DughryColors.beigeRaised),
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
                  if (DughryPortalStore.isAdminPreviewSession)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: DughryColors.beigeSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: DughryColors.goldPrimary),
                      ),
                      child: const Text(
                        'وضع الإدارة المحلي مفعّل. الطلبات والقرارات المتاحة محليًا تُحفظ على هذا الجهاز فقط، ولا تُرسل إلى الخادم.',
                        style: TextStyle(color: DughryColors.inkText, fontSize: 11),
                      ),
                    ),
                  if (_loadingRemoteRequests)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (_remoteRequestsError != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: DughryColors.beigeSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orangeAccent),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(_remoteRequestsError!, style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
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
                      color: DughryColors.beigeSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: DughryColors.goldPrimary.withValues(alpha: .55)),
                    ),
                    child: const Text(
                      'طلبات مقدمي الخدمات تُحمّل من قاعدة بيانات دوجري. بعض إعدادات الأقسام والطلبات التجارية ما زالت محلية في هذه المرحلة.',
                      style: TextStyle(color: DughryColors.inkText, fontSize: 11, height: 1.5),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    _adminMetric('طلبات الانضمام', '${pending.length}', onTap: _showPendingApplicantsDialog),
                    const SizedBox(width: 6),
                    _adminMetric('إعلانات معلقة', '${pendingListings.length}', onTap: _showPendingListingsDialog),
                    const SizedBox(width: 6),
                    _adminMetric('طلبات العملاء', '${orders.length}', onTap: _loadRemoteRequests),
                    const SizedBox(width: 6),
                    _adminMetric('السوق المفتوح', '${pendingListings.length}', onTap: _showMarketplaceAdminOverview),
                  ]),
                  const SizedBox(height: 18),
                  const SizedBox(height: 14),
                  _adminSectionTitle('اختر القسم الذي تريد إدارته'),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _adminNavigationTile(Icons.people_alt_rounded, 'إدارة العميل', 'customers'),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Expanded(child: _adminNavigationTile(
                            Icons.map_rounded, 'إدارة المحافظات', 'governorates')),
                          const SizedBox(width: 9),
                          Expanded(child: _adminNavigationTile(
                            Icons.location_city_rounded, 'إدارة المدن والمراكز', 'centers')),
                        ],
                      ),
                      const SizedBox(height: 9),
                      _adminNavigationTile(
                        Icons.storefront_rounded, 'إدارة مؤدي الخدمة', 'providers'),
                      const SizedBox(height: 9),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 9,
                        crossAxisSpacing: 9,
                        childAspectRatio: 2.35,
                        children: [
                          _adminNavigationTile(Icons.restaurant_rounded, 'إدارة المطاعم', 'restaurants'),
                          _adminNavigationTile(Icons.local_grocery_store_rounded, 'إدارة السوبر ماركت', 'supermarkets'),
                          _adminNavigationTile(Icons.checkroom_rounded, 'إدارة الملابس', 'clothing'),
                          _adminNavigationTile(Icons.electrical_services_rounded, 'إدارة الأجهزة الكهربائية', 'electrical_appliances'),
                          _adminNavigationTile(Icons.car_repair_rounded, 'إدارة قطع الغيار', 'spare_parts'),
                          _adminNavigationTile(Icons.home_repair_service_rounded, 'إدارة الأدوات والمستلزمات المنزلية', 'home_tools'),
                          _adminNavigationTile(Icons.medical_services_rounded, 'إدارة الأطباء', 'doctors'),
                          _adminNavigationTile(Icons.handyman_rounded, 'إدارة الفنيين والعمال', 'technicians'),
                          _adminNavigationTile(Icons.gavel_rounded, 'إدارة المحامين والاستشارات القانونية', 'lawyers'),
                        ],
                      ),
                      const SizedBox(height: 9),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 9,
                        crossAxisSpacing: 9,
                        childAspectRatio: 2.7,
                        children: [
                          _adminNavigationTile(Icons.shopping_bag_rounded, 'الطلبات والمشتريات', 'orders'),
                          _adminNavigationTile(Icons.inventory_2_rounded, 'السوق والمنتجات والأقسام', 'market'),
                          _adminNavigationTile(Icons.payments_rounded, 'الحسابات والعمولات والتقارير', 'finance'),
                          _adminNavigationTile(Icons.percent_rounded, 'نسب دوجري', 'commission'),
                          _adminNavigationTile(Icons.notifications_active_rounded, 'المتابعة والتنبيهات', 'monitoring'),
                          _adminNavigationTile(Icons.local_taxi_rounded, 'إدارة النقل والمواصلات', 'transport'),
                        ],
                      ),
                    ],
                  ),
                  if (_selectedAdminSection != 'home')
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _selectedAdminSection = 'home'),
                        icon: const Icon(Icons.grid_view_rounded),
                        label: const Text('العودة إلى أيقونات الإدارة'),
                      ),
                    ),
                  if (_selectedAdminSection == 'home')
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 22),
                      child: Text('اختر أيقونة من الأعلى لفتح أدوات القسم فقط.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: DughryColors.inkText)),
                    ),
                  if (_selectedAdminSection == 'market') ...[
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
                    color: DughryColors.beigeSurface,
                    child: Row(children: [
                      Expanded(child: SwitchListTile(
                        dense: true,
                        activeColor: DughryColors.goldBright,
                        title: Text(category.titleAr,
                          style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
                        subtitle: Text(
                          DughryAppStateStore.isCategoryVisible(category.id)
                              ? 'ظاهر للعملاء' : 'مخفي عن العملاء',
                          style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                        value: DughryAppStateStore.isCategoryVisible(category.id),
                        onChanged: (visible) async {
                          await DughryAppStateStore.setCategoryVisibility(category.id, visible);
                          if (mounted) setState(() {});
                        },
                      )),
                      IconButton(
                        tooltip: 'تعديل القسم',
                        onPressed: () => _showCategoryEditor(category),
                        icon: const Icon(Icons.edit_outlined, color: DughryColors.inkText)),
                      IconButton(
                        tooltip: 'حذف القسم',
                        onPressed: () => _deleteCategory(category),
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
                    ]),
                  )),
                  const SizedBox(height: 18),
                  ] ,
                  if (_selectedAdminSection == 'market') ...[
                  _adminSectionTitle('إعلانات سوق دوجري المفتوح'),
                  Text('الإعلانات المعلقة: ${pendingListings.length}',
                    style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                  if (pendingListings.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('لا توجد إعلانات جديدة للمراجعة.',
                        style: TextStyle(color: DughryColors.inkText)),
                    ),
                  ...pendingListings.map((item) => Card(
                    color: DughryColors.beigeSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(item.title, style: const TextStyle(
                          color: DughryColors.inkText, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 4),
                        Text('${item.description}\n${item.sellerName} • ${item.sellerPhone}\n${item.price.toStringAsFixed(0)} ج.م • ${item.governorateAr}',
                          style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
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
                        style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
                    ),
                  ...managedListings.map((item) => Card(
                    color: DughryColors.beigeSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(child: Text(item.title,
                              style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900))),
                            Text(item.status.labelAr,
                              style: const TextStyle(color: DughryColors.goldBright, fontSize: 10, fontWeight: FontWeight.w800)),
                          ]),
                          const SizedBox(height: 4),
                          Text('${item.sellerName} • ${item.price.toStringAsFixed(0)} ج.م • ${item.governorateAr}',
                            style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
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
                  ] ,
                  if (_selectedAdminSection == 'customers') ...[
                  _adminSectionTitle('إدارة العملاء'),
                  Card(
                    color: DughryColors.beigeSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(child: Text(
                              'العملاء المعروضون: ${_customers.length}',
                              style: const TextStyle(
                                color: DughryColors.royalNavyDeep,
                                fontSize: 16, fontWeight: FontWeight.w900),
                            )),
                            IconButton(
                              tooltip: 'تحديث القائمة',
                              onPressed: _loadingCustomers ? null : _loadCustomers,
                              icon: const Icon(Icons.refresh, color: DughryColors.goldBright),
                            ),
                          ]),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _customerSearchController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (value) {
                              _customerSearchTerm = value.trim();
                              _loadCustomers();
                            },
                            style: const TextStyle(
                              color: DughryColors.inkText, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'اكتب اسم العميل أو رقم الهاتف ثم اضغط بحث',
                              hintStyle: const TextStyle(
                                color: DughryColors.inkText, fontSize: 12),
                              prefixIcon: const Icon(Icons.search, color: DughryColors.goldBright),
                              suffixIcon: _customerSearchController.text.isEmpty
                                  ? IconButton(
                                      tooltip: 'بحث',
                                      onPressed: () {
                                        _customerSearchTerm = _customerSearchController.text.trim();
                                        _loadCustomers();
                                      },
                                      icon: const Icon(Icons.arrow_forward_rounded,
                                        color: DughryColors.goldBright))
                                  : IconButton(
                                      tooltip: 'مسح البحث',
                                      onPressed: () {
                                        _customerSearchController.clear();
                                        _customerSearchTerm = '';
                                        _loadCustomers();
                                      },
                                      icon: const Icon(Icons.close)),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 14),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: DughryColors.borderSubtle)),
                            ),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            value: _customerStatusFilter,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'تصفية حسب حالة الحساب',
                              labelStyle: const TextStyle(
                                color: DughryColors.inkText, fontSize: 13),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: DughryColors.borderSubtle)),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'all', child: Text('كل العملاء')),
                              DropdownMenuItem(value: 'active', child: Text('الحسابات النشطة')),
                              DropdownMenuItem(value: 'suspended', child: Text('الحسابات الموقوفة')),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              _customerStatusFilter = value;
                              _loadCustomers();
                            },
                          ),
                          const SizedBox(height: 10),
                          if (_loadingCustomers) const LinearProgressIndicator(),
                          if (_customersError != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_customersError!,
                                    style: const TextStyle(
                                      color: Colors.deepOrange, fontSize: 13, height: 1.4)),
                                  TextButton.icon(
                                    onPressed: _loadingCustomers ? null : _loadCustomers,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: const Text('إعادة تحميل العملاء'),
                                  ),
                                ],
                              ),
                            ),
                          Builder(builder: (context) {
                            final visibleCustomers = _customers;
                            if (visibleCustomers.isEmpty &&
                                !_loadingCustomers &&
                                _customersError == null) {
                              final hasCustomerFilter =
                                  _customerSearchTerm.trim().isNotEmpty ||
                                  _customerStatusFilter != 'all';
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 18),
                                child: Center(child: Text(
                                  hasCustomerFilter
                                      ? 'لا توجد نتائج مطابقة للبحث أو التصفية.'
                                      : 'لا توجد حسابات عملاء مسجلة حتى الآن.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: DughryColors.inkText, fontSize: 14, height: 1.5),
                                )),
                              );
                            }
                            return Column(
                              children: visibleCustomers.map((customer) => Card(
                                margin: const EdgeInsets.only(top: 9),
                                color: Colors.white,
                                elevation: 1,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(13),
                                  side: BorderSide(color: DughryColors.borderSubtle)),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(13),
                                  onTap: () => _showCustomerDetails(customer),
                                  child: Padding(
                                    padding: const EdgeInsets.all(11),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        FutureBuilder<String?>(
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
                                            radius: 25,
                                            backgroundColor: DughryColors.beigeRaised,
                                            backgroundImage: snapshot.data == null
                                                ? null : NetworkImage(snapshot.data!),
                                            child: snapshot.data == null
                                                ? const Icon(Icons.person_outline,
                                                    color: DughryColors.inkText, size: 25)
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(width: 11),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                customer['full_name']?.toString().trim().isNotEmpty == true
                                                    ? customer['full_name'].toString()
                                                    : 'بدون اسم',
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: DughryColors.royalNavyDeep,
                                                  fontSize: 14, fontWeight: FontWeight.w900),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(customer['phone']?.toString() ?? 'لا يوجد هاتف',
                                                style: const TextStyle(
                                                  color: DughryColors.inkText, fontSize: 13)),
                                              const SizedBox(height: 3),
                                              Text(
                                                '${customer['governorate_ar'] ?? ''} • ${customer['center_ar'] ?? ''}',
                                                maxLines: 2,
                                                style: const TextStyle(
                                                  color: DughryColors.inkText,
                                                  fontSize: 12, height: 1.35),
                                              ),
                                              const SizedBox(height: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 9, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: customer['account_status'] == 'suspended'
                                                      ? const Color(0xFFFFE8D8)
                                                      : const Color(0xFFE2F3E9),
                                                  borderRadius: BorderRadius.circular(20),
                                                ),
                                                child: Text(
                                                  customer['account_status'] == 'suspended'
                                                      ? 'موقوف مؤقتًا' : 'نشط',
                                                  style: TextStyle(
                                                    color: customer['account_status'] == 'suspended'
                                                        ? const Color(0xFF9A3D16)
                                                        : const Color(0xFF17643C),
                                                    fontSize: 11, fontWeight: FontWeight.w800),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: 'فتح ملف العميل',
                                              visualDensity: VisualDensity.compact,
                                              onPressed: () => _showCustomerDetails(customer),
                                              icon: const Icon(Icons.folder_open_outlined,
                                                color: DughryColors.goldBright),
                                            ),
                                            IconButton(
                                              tooltip: customer['account_status'] == 'suspended'
                                                  ? 'إعادة تفعيل الحساب' : 'إيقاف الحساب مؤقتًا',
                                              visualDensity: VisualDensity.compact,
                                              onPressed: (_loadingCustomers || _loadingMoreCustomers)
                                                  ? null : () => _setCustomerStatus(customer),
                                              icon: Icon(
                                                customer['account_status'] == 'suspended'
                                                    ? Icons.lock_open_rounded : Icons.block_rounded,
                                                color: customer['account_status'] == 'suspended'
                                                    ? const Color(0xFF238451) : Colors.deepOrange,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )).toList(),
                            );
                          }),
                          if (_hasMoreCustomers) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _loadingMoreCustomers || _loadingCustomers
                                    ? null : () => _loadCustomers(loadMore: true),
                                icon: _loadingMoreCustomers
                                    ? const SizedBox(
                                        width: 16, height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.expand_more_rounded),
                                label: Text(_loadingMoreCustomers
                                    ? 'جارٍ تحميل المزيد...' : 'تحميل 20 عميلًا إضافيًا'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ] ,
                  if (_selectedAdminSection == 'orders' || _selectedAdminSection == 'restaurants' || _selectedAdminSection == 'supermarkets' || _selectedAdminSection == 'clothing' || _selectedAdminSection == 'electrical_appliances' || _selectedAdminSection == 'spare_parts' || _selectedAdminSection == 'home_tools' || _selectedAdminSection == 'doctors' || _selectedAdminSection == 'technicians' || _selectedAdminSection == 'lawyers' || _selectedAdminSection == 'finance' || _selectedAdminSection == 'commission' || _selectedAdminSection == 'monitoring' || _selectedAdminSection == 'transport') ...[
                  _adminSectionTitle(_selectedAdminSection == 'restaurants' ? 'إدارة المطاعم المستقلة — الطلبات والعمولات والحركة' : _selectedAdminSection == 'supermarkets' ? 'إدارة السوبر ماركت — المتاجر والمنتجات' : _selectedAdminSection == 'clothing' ? 'إدارة الملابس — المتاجر والبضاعة والطلبات' : _selectedAdminSection == 'electrical_appliances' ? 'إدارة الأجهزة الكهربائية — المتاجر والبضاعة والطلبات' : _selectedAdminSection == 'spare_parts' ? 'إدارة قطع الغيار — المتاجر والبضاعة والطلبات' : _selectedAdminSection == 'home_tools' ? 'إدارة الأدوات والمستلزمات المنزلية — المتاجر والبضاعة والطلبات' : _selectedAdminSection == 'doctors' ? 'إدارة الأطباء والحجوزات الطبية' : _selectedAdminSection == 'technicians' ? 'إدارة الفنيين والعمال وطلبات الصيانة' : _selectedAdminSection == 'lawyers' ? 'إدارة المحامين والاستشارات القانونية' : _selectedAdminSection == 'finance' ? 'الحسابات والعمولات والتقارير' : _selectedAdminSection == 'commission' ? 'إعدادات نسب دوجري' : _selectedAdminSection == 'monitoring' ? 'مركز المتابعة والتنبيهات وحساب عمولة دوجري' : _selectedAdminSection == 'transport' ? 'إدارة النقل والمواصلات — كشف السائقين والتسويات' : 'طلبات العملاء ومتابعتها'),
                  if (_selectedAdminSection == 'supermarkets')
                    const _DughrySupermarketAdminPanel(),
                  if (_selectedAdminSection == 'clothing')
                    const _DughryClothingAdminPanel(),
                  if (_selectedAdminSection == 'electrical_appliances')
                    const _DughryElectricalAppliancesAdminPanel(),
                  if (_selectedAdminSection == 'spare_parts')
                    const _DughrySparePartsAdminPanel(),
                  if (_selectedAdminSection == 'home_tools')
                    const _DughryHomeToolsAdminPanel(),
                  if (_selectedAdminSection == 'doctors')
                    const _DughryProfessionalDepartmentAdminPanel(role: UserRoleType.doctor, categoryKey: 'doctor_booking', title: 'إدارة الأطباء'),
                  if (_selectedAdminSection == 'technicians')
                    const _DughryProfessionalDepartmentAdminPanel(role: UserRoleType.technician, categoryKey: 'technicians', title: 'إدارة الفنيين والعمال'),
                  if (_selectedAdminSection == 'lawyers')
                    const _DughryProfessionalDepartmentAdminPanel(role: UserRoleType.lawyer, categoryKey: 'lawyers', title: 'إدارة المحامين'),
                  if (_selectedAdminSection == 'restaurants') ...[
                    const _DughryRestaurantAccountsPanel(),
                    const SizedBox(height: 8),
                    Row(children: [
                      _adminMetric('عدد الطلبات', restaurantOrders.length.toString()),
                      const SizedBox(width: 6),
                      _adminMetric('إجمالي المبيعات', restaurantSalesTotal.toStringAsFixed(2) + ' ج.م'),
                      const SizedBox(width: 6),
                      _adminMetric('عمولة دوجري المحفوظة', restaurantCommissionTotal.toStringAsFixed(2) + ' ج.م'),
                    ]),
                    const SizedBox(height: 8),
                    const _DughryRestaurantCommissionPanel(),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: Text('طلبات المطاعم: ${restaurantOrders.length}', style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900))),
                      TextButton.icon(onPressed: _loadingRemoteOrders ? null : _refreshAdminOrders, icon: const Icon(Icons.refresh_rounded), label: const Text('تحديث')),
                    ]),
                  ],
                  if (_selectedAdminSection == 'monitoring') _buildMonitoringPanel(),
                  if (_selectedAdminSection == 'transport') const TransportAdminManagementPanel(),
                  if (_selectedAdminSection == 'finance')
                    const _DughryAdminFinancePanel(),
                  if (_selectedAdminSection == 'commission')
                    const _DughryAdminCommissionPanel(),
                  if (_selectedAdminSection == 'orders' || _selectedAdminSection == 'restaurants') ...[
                  if (_selectedAdminSection == 'orders') Row(children: [
                    const Expanded(child: Text('قائمة الطلبات المحفوظة على الخادم', style: TextStyle(color: DughryColors.inkText, fontSize: 11))),
                    TextButton.icon(
                      onPressed: _loadingRemoteOrders ? null : _refreshAdminOrders,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('تحديث الطلبات'),
                    ),
                  ]),
                  if (_loadingRemoteOrders) const LinearProgressIndicator(),
                  if (_remoteOrdersError != null) Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_remoteOrdersError!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 11)),
                  ),
                  if (visibleOrders.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(_selectedAdminSection == 'restaurants' ? 'لا توجد طلبات مطاعم مسجلة حتى الآن.' : 'لا توجد طلبات مسجلة على خادم دوجري حتى الآن.',
                        style: TextStyle(color: DughryColors.inkText)),
                    ),
                  ...visibleOrders.map((order) => Card(
                    color: DughryColors.beigeSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text('طلب ${order.orderId}',
                            style: const TextStyle(color: DughryColors.inkText,
                              fontWeight: FontWeight.w900))),
                          Text('${order.totalAmount.toStringAsFixed(2)} ج.م',
                            style: const TextStyle(color: DughryColors.goldBright,
                              fontWeight: FontWeight.w900)),
                        ]),
                        const SizedBox(height: 6),
                        Text('العميل: ${order.customerFullName.isEmpty ? 'طلب قديم' : order.customerFullName} • ${order.customerPhone}\nالعنوان: ${order.addressText}\n${order.summaryText}\nالمحافظة: ${order.governorateAr}\n${_isRestaurantOrder(order) ? 'إشراف دوجري: متابعة فقط' : 'موافقة الإدارة: ${order.adminApprovalStatus == 'approved' ? 'مقبول' : order.adminApprovalStatus == 'rejected' ? 'مرفوض' : 'بانتظار المراجعة'}'}\nالتجهيز: ${order.preparationStatus}\nالتسليم: ${order.deliveryStatus}\nالدفع: ${order.paymentStatus}\nتأكيد العميل للدفع: ${order.customerPaidAt == null ? 'لم يؤكد' : 'مؤكد'} • تأكيد التاجر للتحصيل: ${order.merchantPaidAt == null ? 'لم يؤكد' : 'مؤكد'}\nحالة استلام العميل: ${order.customerReceivedAt == null ? 'لم يؤكد' : 'مؤكد'}\nالحالة: ${order.statusText}',
                          style: const TextStyle(color: DughryColors.inkText, fontSize: 11, height: 1.5)),
                        const SizedBox(height: 6),
                        Wrap(spacing: 4, runSpacing: 2, children: [
                          if (!_isRestaurantOrder(order)) ...[
TextButton(
                            onPressed: order.adminApprovalStatus == 'approved' ? null : () => _saveOrderChanges(order.orderId, {
                              'admin_approval_status': 'approved',
                              'status_text': 'تمت موافقة الإدارة',
                            }),
                            child: const Text('موافقة')),
                          TextButton(
                            onPressed: order.adminApprovalStatus == 'rejected' ? null : () => _saveOrderChanges(order.orderId, {
                              'admin_approval_status': 'rejected',
                              'status_text': 'رفضت الإدارة الطلب',
                            }),
                            child: const Text('رفض'))
                           ],
                          TextButton(
                            onPressed: !_isRestaurantOrder(order) && order.adminApprovalStatus != 'approved' ? null : () => _saveOrderChanges(order.orderId, {
                              'preparation_status': 'preparing',
                              'status_text': 'قيد التجهيز',
                            }),
                            child: const Text('قيد التجهيز')),
                          TextButton(
                            onPressed: !_isRestaurantOrder(order) && order.adminApprovalStatus != 'approved' ? null : () => _saveOrderChanges(order.orderId, {
                              'preparation_status': 'ready',
                              'status_text': 'تم التجهيز',
                            }),
                            child: const Text('جاهز')),
                          TextButton(
                            onPressed: order.preparationStatus != 'ready' ? null : () => _saveOrderChanges(order.orderId, {
                              'delivery_status': 'out_for_delivery',
                              'status_text': 'خرج للتسليم',
                            }),
                            child: const Text('خرج للتسليم')),
                          TextButton(
                            onPressed: order.deliveryStatus != 'out_for_delivery' ? null : () => _saveOrderChanges(order.orderId, {
                              'delivery_status': 'delivered',
                              'status_text': 'تم التسليم',
                            }),
                            child: const Text('تم التسليم')),
                          TextButton.icon(
                            onPressed: () => _deleteOrder(order),
                            icon: const Icon(Icons.delete_outline_rounded, color: DughryColors.crimsonRed),
                            label: const Text('حذف الطلب', style: TextStyle(color: DughryColors.crimsonRed)),
                          ),
                          const SizedBox.shrink(),
                        ]),
                        Text('نسبة دوجري: ${order.commissionRate.toStringAsFixed(2)}% • المستحق: ${order.commissionAmount.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800)),
                        if (_selectedAdminSection == 'restaurants')
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: const Text('سجل حركة الطلب', style: TextStyle(color: DughryColors.inkText, fontSize: 12, fontWeight: FontWeight.w800)),
                            children: [
                              FutureBuilder<List<Map<String, dynamic>>>(
                                future: _loadRestaurantOrderEvents(order.orderId),
                                builder: (context, snapshot) {
                                  if (snapshot.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(10), child: LinearProgressIndicator());
                                  if (snapshot.hasError) return Padding(padding: const EdgeInsets.all(8), child: Text('تعذر تحميل سجل الحركة: ${snapshot.error}', style: const TextStyle(color: DughryColors.inkText, fontSize: 10)));
                                  final events = snapshot.data ?? const [];
                                  if (events.isEmpty) return const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد حركات مسجلة لهذا الطلب.', style: TextStyle(color: DughryColors.inkText, fontSize: 10)));
                                  return Column(children: events.map((event) {
                                    final at = DateTime.tryParse(event['created_at']?.toString() ?? '')?.toLocal();
                                    final label = (event['note']?.toString().trim().isNotEmpty ?? false) ? event['note'].toString() : _restaurantEventLabel(event['event_type']?.toString() ?? '');
                                    return ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(label, style: const TextStyle(color: DughryColors.inkText, fontSize: 11)), subtitle: Text('${event['actor_role'] ?? '—'} • ${at?.toString().substring(0, 16) ?? '—'}', style: const TextStyle(color: DughryColors.inkText, fontSize: 9)));
                                  }).toList());
                                },
                              ),
                            ],
                          ),
                      ]),
                    ),
                  )),
                  ],
                  const SizedBox(height: 18),
                  ] ,
                  if (_selectedAdminSection == 'governorates') ...[
                  _adminSectionTitle('إدارة المحافظات — فتح وإغلاق'),
                  ...DughryLocationStore.governorates.map((gov) => SwitchListTile(
                    dense: true,
                    activeColor: DughryColors.goldBright,
                    title: Text(gov.nameAr,
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
                    subtitle: Text(DughryLocationStore.governorateAvailabilityLabel(gov),
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                    value: DughryLocationStore.isGovernorateAvailable(gov),
                    onChanged: (value) async {
                      await DughryLocationStore.setGovernorateAvailability(gov.id, value);
                      if (mounted) setState(() {});
                    },
                  )),
                  const SizedBox(height: 10),
                  ] ,
                  if (_selectedAdminSection == 'centers') ...[
                  _adminSectionTitle('إدارة المراكز والمدن'),
                  DropdownButtonFormField<String>(
                    value: _areaGovId,
                    dropdownColor: DughryColors.beigeSurface,
                    decoration: const InputDecoration(
                      labelText: 'اختر المحافظة',
                      filled: true, fillColor: DughryColors.beigeSurface),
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
                    style: const TextStyle(color: DughryColors.inkText, fontSize: 12),
                    decoration: InputDecoration(
                      hintText: 'ابحث عن مركز أو مدينة',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: query.isEmpty ? null : IconButton(
                        onPressed: () { _areaSearchController.clear(); setState(() {}); },
                        icon: const Icon(Icons.close, size: 18)),
                      filled: true, fillColor: DughryColors.beigeSurface),
                  ),
                  Text('عدد الاختيارات: ${centers.length}',
                    style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                  if (filteredCenters.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('لا توجد مراكز مسجلة لهذه المحافظة.',
                        style: TextStyle(color: DughryColors.inkText)),
                    ),
                  ...filteredCenters.map((center) => SwitchListTile(
                    dense: true,
                    activeColor: DughryColors.goldBright,
                    title: Text(center, style: const TextStyle(
                      color: DughryColors.inkText, fontSize: 12)),
                    subtitle: Text(
                      DughryLocationStore.isCenterAvailable(_areaGovId, center)
                          ? 'متاح للعملاء' : 'مغلق / قريباً',
                      style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                    value: DughryLocationStore.isCenterAvailable(_areaGovId, center),
                    onChanged: (enabled) async {
                      await DughryLocationStore.setCenterAvailability(_areaGovId, center, enabled);
                      if (mounted) setState(() {});
                    },
                  )),
                  const SizedBox(height: 18),
                  ] ,
                  if (_selectedAdminSection == 'providers') ...[
                  _adminSectionTitle('طلبات تعديل بيانات مقدمي الخدمات'),
                  if (_pendingProfileChanges.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('لا توجد تعديلات بيانات معلقة حالياً.',
                        style: TextStyle(color: DughryColors.inkText)),
                    ),
                  ..._pendingProfileChanges.map((change) {
                    final data = Map<String, dynamic>.from(
                      change['requested_changes'] as Map);
                    return Card(
                      color: DughryColors.beigeSurface,
                      child: ListTile(
                        onTap: () => _reviewProviderProfileChange(change),
                        title: Text(data['full_name'] as String? ?? 'مقدم خدمة',
                          style: const TextStyle(color: DughryColors.inkText,
                            fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          '${data['phone'] ?? ''} • ${data['primary_detail'] ?? ''}',
                          style: const TextStyle(color: DughryColors.inkText,
                            fontSize: 11)),
                        trailing: const Icon(Icons.rate_review_outlined,
                          color: DughryColors.goldBright),
                      ),
                    );
                  }),
                  _adminSectionTitle('طلبات انضمام مقدمي الخدمات'),
                  Text('طلبات معلقة: ${pendingProviders.length}',
                    style: const TextStyle(color: DughryColors.inkText,
                      fontSize: 11)),
                  if (pendingProviders.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text('لا توجد طلبات انضمام معلقة حالياً.',
                        style: TextStyle(color: DughryColors.inkText)),
                    ),
                  ...pendingProviders.map((record) => Card(
                    color: DughryColors.beigeSurface,
                    child: ListTile(
                      onTap: () => _reviewApplicant(record),
                      title: Text(record.fullName, style: const TextStyle(
                        color: DughryColors.inkText,
                        fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        '${record.role.labelAr} • ${record.phone}\n'
                        '${record.governorateAr} • ${record.addressOrCenter}',
                        style: const TextStyle(color: DughryColors.inkText,
                          fontSize: 11)),
                      isThreeLine: true,
                      trailing: const Icon(Icons.visibility_rounded,
                        color: DughryColors.goldBright),
                    ),
                  )),
                  _adminSectionTitle(_providerRoleFilter == 'restaurantOwner'
                      ? 'إدارة المطاعم — حسابات المطاعم'
                      : 'دليل مقدمي الخدمات والحسابات'),
                  Row(children: [
                    Expanded(child: Text(
                      'الإجمالي: $providersCount • التجار: $merchants • '
                      'الأطباء: $doctors • الفنيون: $technicians • السائقون: $drivers',
                      style: const TextStyle(color: DughryColors.inkText,
                        fontSize: 11, fontWeight: FontWeight.w800))),
                    IconButton(
                      tooltip: 'تحديث الدليل من الخادم',
                      onPressed: !DughryPortalStore.isAdminAuthenticated ||
                              DughryPortalStore.isAdminPreviewSession ||
                              _loadingRemoteRequests
                          ? null
                          : () async {
                              setState(() => _loadingRemoteRequests = true);
                              try {
                                await DughryPortalStore.refreshRemoteRequests();
                                if (mounted) setState(() {});
                              } catch (error) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content:
                                      Text('تعذر تحديث الدليل: $error')));
                                }
                              } finally {
                                if (mounted) {
                                  setState(() => _loadingRemoteRequests = false);
                                }
                              }
                            },
                      icon: const Icon(Icons.refresh_rounded,
                        color: DughryColors.goldBright),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _providerSearchController,
                    onChanged: (_) => setState(() => _providerVisibleLimit = 20),
                    style: const TextStyle(color: DughryColors.inkText,
                      fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'ابحث باسم مقدم الخدمة أو رقم الهاتف',
                      prefixIcon: const Icon(Icons.search,
                        color: DughryColors.goldBright),
                      suffixIcon: _providerSearchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'مسح البحث',
                              onPressed: () {
                                _providerSearchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close)),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: DropdownButtonFormField<String>(
                      value: _providerRoleFilter,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'نوع مقدم الخدمة',
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8)),
                      items: const [
                        DropdownMenuItem(value: 'all',
                          child: Text('كل الأنواع')),
                        DropdownMenuItem(value: 'merchant',
                          child: Text('التجار')),
                        DropdownMenuItem(value: 'restaurantOwner',
                          child: Text('أصحاب المطاعم')),
                        DropdownMenuItem(value: 'doctor',
                          child: Text('الأطباء')),
                        DropdownMenuItem(value: 'technician',
                          child: Text('الفنيون')),
                        DropdownMenuItem(value: 'transportProvider',
                          child: Text('السائقون')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _providerRoleFilter = value;
                            _providerVisibleLimit = 20;
                          });
                        }
                      },
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: DropdownButtonFormField<String>(
                      value: _providerStatusFilter,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'حالة الحساب',
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8)),
                      items: const [
                        DropdownMenuItem(value: 'all',
                          child: Text('كل الحالات')),
                        DropdownMenuItem(value: 'active',
                          child: Text('نشط')),
                        DropdownMenuItem(value: 'suspended',
                          child: Text('موقوف')),
                        DropdownMenuItem(value: 'pending',
                          child: Text('معلق')),
                        DropdownMenuItem(value: 'rejected',
                          child: Text('مرفوض')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _providerStatusFilter = value;
                            _providerVisibleLimit = 20;
                          });
                        }
                      },
                    )),
                  ]),
                  const SizedBox(height: 8),
                  Builder(builder: (context) {
                    String normalize(String value) => value.toLowerCase()
                        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
                        .replaceAll('أ', 'ا')
                        .replaceAll('إ', 'ا')
                        .replaceAll('آ', 'ا')
                        .replaceAll('ى', 'ي')
                        .replaceAll('ة', 'ه');
                    final term = normalize(_providerSearchController.text.trim());
                    final filtered = managedProviders.where((record) {
                      final isDoctor = record.role == UserRoleType.doctor;
                      final isTechnician =
                          record.role == UserRoleType.technician;
                      final isDriver =
                          record.role == UserRoleType.transportProvider;
                      final isMerchant =
                          !isDoctor && !isTechnician && !isDriver &&
                          record.role != UserRoleType.restaurantOwner;
                      final roleMatch = _providerRoleFilter == 'all' ||
                          (_providerRoleFilter == 'doctor' && isDoctor) ||
                          (_providerRoleFilter == 'technician' &&
                              isTechnician) ||
                          (_providerRoleFilter == 'transportProvider' &&
                              isDriver) ||
                          (_providerRoleFilter == 'merchant' && isMerchant) ||
                          (_providerRoleFilter == 'restaurantOwner' &&
                              record.role == UserRoleType.restaurantOwner);
                      final statusMatch = _providerStatusFilter == 'all' ||
                          (_providerStatusFilter == 'pending' &&
                              record.status ==
                                  RegistrationStatus.pendingAdmin) ||
                          (_providerStatusFilter == 'active' &&
                              record.status == RegistrationStatus.active) ||
                          (_providerStatusFilter == 'suspended' &&
                              record.status == RegistrationStatus.suspended) ||
                          (_providerStatusFilter == 'rejected' &&
                              record.status == RegistrationStatus.rejected);
                      final textMatch = term.isEmpty ||
                          normalize(record.fullName).contains(term) ||
                          normalize(record.phone).contains(term);
                      return roleMatch && statusMatch && textMatch;
                    }).toList();
                    // Render a bounded page instead of building every provider card
                    // at once inside the parent ListView. Large directories can otherwise
                    // create a very heavy widget tree during scrolling on low-memory phones.
                    final visibleFiltered = filtered.take(_providerVisibleLimit).toList();
                    final active = visibleFiltered.where((r) =>
                        r.status == RegistrationStatus.active).toList();
                    final suspended = visibleFiltered.where((r) =>
                        r.status == RegistrationStatus.suspended).toList();
                    final pending = visibleFiltered.where((r) =>
                        r.status == RegistrationStatus.pendingAdmin).toList();
                    final rejected = visibleFiltered.where((r) =>
                        r.status == RegistrationStatus.rejected).toList();

                    Widget providerCard(RegistrationRequestRecord record) {
                      final busy = _providerStatusUpdatingIds.contains(record.id);
                      final isActive = record.status == RegistrationStatus.active;
                      final isSuspended = record.status == RegistrationStatus.suspended;
                      final isPending = record.status == RegistrationStatus.pendingAdmin;
                      final statusLabel = isActive ? 'نشط' : isSuspended ? 'موقوف' : isPending ? 'بانتظار المراجعة' : 'مرفوض';
                      final statusColor = isActive ? const Color(0xFF287A58) : isSuspended ? Colors.deepOrange : isPending ? DughryColors.goldBright : Colors.redAccent;
                      final detail = record.primaryDetail.trim().isEmpty ? 'التفاصيل غير مسجلة' : record.primaryDetail.trim();
                      return Card(
                        color: DughryColors.beigeSurface,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _showProviderDetails(record),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      record.role == UserRoleType.doctor
                                          ? Icons.medical_services_rounded
                                          : record.role == UserRoleType.technician
                                              ? Icons.handyman_rounded
                                              : record.role == UserRoleType.transportProvider
                                                  ? Icons.local_taxi_rounded
                                                  : Icons.storefront_rounded,
                                      color: DughryColors.goldBright,
                                      size: 19,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(record.fullName,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: DughryColors.inkText,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                Text(record.role.labelAr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: DughryColors.goldBright,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800)),
                                const SizedBox(height: 3),
                                Text(detail,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: DughryColors.inkText,
                                    fontSize: 10)),
                                const SizedBox(height: 3),
                                Text(record.phone,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: DughryColors.inkText,
                                    fontSize: 10)),
                                Text('${record.governorateAr} • ${record.addressOrCenter}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: DughryColors.inkText,
                                    fontSize: 9)),
                                const SizedBox(height: 7),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: .12),
                                    borderRadius: BorderRadius.circular(8)),
                                  child: Text(statusLabel,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900)),
                                ),
                                const SizedBox(height: 4),
                                Text('اضغط لعرض الخدمات والأسعار',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: DughryColors.royalNavyDeep.withValues(alpha: .8),
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700)),
                                if (isActive || isSuspended) ...[
                                  const SizedBox(height: 3),
                                  TextButton(
                                    onPressed: busy ||
                                            !DughryPortalStore.isAdminAuthenticated ||
                                            DughryPortalStore.isAdminPreviewSession
                                        ? null
                                        : () => _updateProviderAccountStatus(
                                            record,
                                            isActive
                                                ? RegistrationStatus.suspended
                                                : RegistrationStatus.active),
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(vertical: 2)),
                                    child: busy
                                        ? const SizedBox(width: 15, height: 15,
                                            child: CircularProgressIndicator(strokeWidth: 2))
                                        : Text(isActive ? 'إيقاف مؤقت' : 'إعادة تفعيل',
                                            style: TextStyle(
                                              color: isActive ? Colors.redAccent : const Color(0xFF287A58),
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    Widget providerGrid(List<RegistrationRequestRecord> records) {
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final cardWidth = (constraints.maxWidth - 8) / 2;
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: records.map((record) => SizedBox(
                              width: cardWidth,
                              child: providerCard(record),
                            )).toList(),
                          );
                        },
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('نتائج البحث والتصفية: ${filtered.length}',
                          style: const TextStyle(
                            color: DughryColors.inkText, fontSize: 11)),
                        if (filtered.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(14),
                            child: Text('لا توجد نتائج مطابقة.',
                              style: TextStyle(
                                color: DughryColors.inkText)))
                        else ...[
                          if (pending.isNotEmpty) ...[
                            _adminSectionTitle('طلبات معلقة ضمن النتائج'),
                            providerGrid(pending),
                          ],
                          if (active.isNotEmpty) ...[
                            _adminSectionTitle('الحسابات النشطة'),
                            providerGrid(active),
                          ],
                          if (suspended.isNotEmpty) ...[
                            _adminSectionTitle('الحسابات الموقوفة'),
                            providerGrid(suspended),
                          ],
                          if (rejected.isNotEmpty) ...[
                            _adminSectionTitle('الطلبات المرفوضة'),
                            providerGrid(rejected),
                          ],
                        ],
                        if (visibleFiltered.length < filtered.length) ...[
                          const SizedBox(height: 12),
                          Center(
                            child: OutlinedButton.icon(
                              onPressed: () => setState(() {
                                _providerVisibleLimit =
                                    (_providerVisibleLimit + 20).clamp(20, filtered.length).toInt();
                              }),
                              icon: const Icon(Icons.expand_more_rounded),
                              label: Text('عرض المزيد (${filtered.length - visibleFiltered.length} متبقٍ)'),
                            ),
                          ),
                        ],
                      ],
                    );
                  }),
                  ],
                  const SizedBox(height: 22),
                ],
              ),
            ),
          ],
        ),
          ),
        ),
      ),
    );
  }

  Widget _adminSectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 4),
    child: Text(title, style: const TextStyle(
      color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 14)),
  );

  Widget _adminNavigationTile(IconData icon, String label, String section) {
    final selected = _selectedAdminSection == section;
    return Material(
      color: selected ? DughryColors.royalNavyDeep : DughryColors.royalNavyCard,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          setState(() {
            _selectedAdminSection = section;
            if (section == 'providers') {
              _providerRoleFilter = 'all';
              _providerStatusFilter = 'all';
              _providerVisibleLimit = 20;
              _providerSearchController.clear();
            }
          });
          if (section == 'customers') unawaited(_loadCustomers());
          if (section == 'orders') unawaited(_refreshAdminOrders());
          if (section == 'monitoring') unawaited(_loadMonitoringData());
          if (section == 'restaurants') unawaited(_refreshAdminOrders());
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? DughryColors.goldBright : DughryColors.royalNavyMid,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(children: [
            Icon(icon, color: DughryColors.silverBright, size: 23),
            const SizedBox(width: 8),
            Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: DughryColors.textLight,
                fontSize: 11, fontWeight: FontWeight.w800))),
          ]),
        ),
      ),
    );
  }

  Widget _adminMetric(String title, String value, {VoidCallback? onTap}) => Expanded(
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
          decoration: BoxDecoration(
            color: DughryColors.beigeSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: DughryColors.borderSubtle)),
          child: Column(children: [
            Text(value, style: const TextStyle(color: DughryColors.goldBright,
              fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(title, textAlign: TextAlign.center,
              style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
            if (onTap != null)
              const Padding(
                padding: EdgeInsets.only(top: 3),
                child: Icon(Icons.touch_app_rounded, size: 12, color: DughryColors.inkText),
              ),
          ]),
        ),
      ),
    ),
  );
}

class _DughrySupermarketAdminPanel extends StatefulWidget {
  const _DughrySupermarketAdminPanel();

  @override
  State<_DughrySupermarketAdminPanel> createState() => _DughrySupermarketAdminPanelState();
}

class _DughrySupermarketAdminPanelState extends State<_DughrySupermarketAdminPanel> {
  bool _loading = true;
  final Set<String> _busyIds = {};
  final TextEditingController _search = TextEditingController();
  String _status = 'الكل';
  String? _error;
  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _orders = [];
  String? _ordersError;
  bool _globalCommissionEnabled = false;
  double _globalCommissionRate = 0;
  Map<String, Map<String, dynamic>> _providerCommissionRates = {};
  List<Map<String, dynamic>> _commissionHistory = [];
  List<Map<String, dynamic>> _commissionLedger = [];
  SupabaseClient get _client => dughryAdminSupabase;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() { _search.dispose(); super.dispose(); }

  Future<void> _load() async {
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'إدارة السوبر ماركت تحتاج جلسة إدارة موثقة.';
      });
      return;
    }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final rows = await _client.from('registration_requests')
          .select('id,full_name,store_name,phone,email,governorate_ar,address_or_center,primary_detail,status,created_at,accepted_contract,contract_version,accepted_at')
          .eq('role', 'merchant')
          .eq('primary_detail', 'مواد غذائية وسوبر ماركت')
          .order('created_at', ascending: false);
      final accounts = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      final providerIds = accounts
          .map((account) => account['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty).toList();
      var orders = <Map<String, dynamic>>[];
      String? ordersError;
      var globalCommissionEnabled = false;
      var globalCommissionRate = 0.0;
      var providerCommissionRates = <String, Map<String, dynamic>>{};
      var commissionHistory = <Map<String, dynamic>>[];
      var commissionLedger = <Map<String, dynamic>>[];
      try {
        final globalRow = await _client.from('supermarket_commission_settings')
            .select('commission_enabled,commission_rate')
            .eq('singleton', true).maybeSingle();
        if (globalRow != null) {
          globalCommissionEnabled = globalRow['commission_enabled'] == true;
          globalCommissionRate = (globalRow['commission_rate'] as num?)?.toDouble() ?? 0;
        }
        if (providerIds.isNotEmpty) {
          final rateRows = await _client.from('supermarket_provider_commission_rates')
              .select('provider_id,commission_enabled,commission_rate,effective_at')
              .inFilter('provider_id', providerIds);
          for (final row in (rateRows as List)) {
            final rate = Map<String, dynamic>.from(row as Map);
            providerCommissionRates[rate['provider_id'].toString()] = rate;
          }
        }
        final historyRows = await _client.from('supermarket_commission_history')
            .select('scope,provider_id,commission_enabled,commission_rate,effective_at,changed_at,note')
            .order('changed_at', ascending: false).limit(8);
        commissionHistory = (historyRows as List)
            .map((row) => Map<String, dynamic>.from(row as Map)).toList();
        final ledgerRows = await _client.from('supermarket_commission_ledger')
            .select('order_id,provider_id,provider_name,order_total,commission_rate,commission_amount,completed_at')
            .order('completed_at', ascending: false).limit(100);
        commissionLedger = (ledgerRows as List)
            .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      } catch (error) {
        ordersError = 'تعذر تحميل إعدادات عمولة السوبر ماركت: $error';
      }
      if (providerIds.isNotEmpty) {
        try {
          final orderRows = await _client.from('customer_orders')
              .select('order_id,created_at,customer_full_name,customer_phone,address_text,governorate_ar,summary_text,total_amount,status_text,payment_status,commission_rate,commission_amount,assigned_provider_id,customer_paid_at,merchant_paid_at,delivery_status,customer_order_items(product_name,quantity,unit_price)')
              .inFilter('assigned_provider_id', providerIds)
              .order('created_at', ascending: false)
              .limit(200);
          orders = (orderRows as List)
              .map((row) => Map<String, dynamic>.from(row as Map)).toList();
        } catch (error) {
          ordersError = 'تعذر تحميل طلبات متاجر السوبر ماركت: $error';
        }
      }
      if (!mounted) return;
      setState(() {
        _accounts = accounts;
        _orders = orders;
        _ordersError = ordersError;
        _globalCommissionEnabled = globalCommissionEnabled;
        _globalCommissionRate = globalCommissionRate;
        _providerCommissionRates = providerCommissionRates;
        _commissionHistory = commissionHistory;
        _commissionLedger = commissionLedger;
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'تعذر تحميل متاجر السوبر ماركت: $error';
      });
    }
  }

  String _statusLabel(String value) => switch (value) {
    'active' => 'نشط',
    'suspended' => 'موقوف',
    'rejected' => 'مرفوض',
    _ => 'بانتظار المراجعة',
  };

  Future<void> _setStatus(Map<String, dynamic> account, String next) async {
    final id = account['id']?.toString() ?? '';
    final current = account['status']?.toString() ?? '';
    if (id.isEmpty || _busyIds.contains(id)) return;
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('سجّل الدخول بحساب الإدارة قبل تعديل حالة المتجر.')));
      return;
    }
    if (next == 'active' &&
        (account['accepted_contract'] != true ||
         (account['contract_version']?.toString().trim().isNotEmpty ?? false) == false ||
         account['accepted_at'] == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يمكن اعتماد المتجر قبل تسجيل موافقة العقد وإصداره وتاريخ الموافقة.')));
      return;
    }
    setState(() => _busyIds.add(id));
    try {
      final changed = await _client.from('registration_requests')
          .update({'status': next})
          .eq('id', id)
          .eq('role', 'merchant')
          .eq('primary_detail', 'مواد غذائية وسوبر ماركت')
          .eq('status', current)
          .select('id');
      if ((changed as List).isEmpty) {
        throw StateError('تغيرت حالة المتجر. حدّث القائمة وحاول مرة أخرى.');
      }
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(next == 'active' ? 'تم اعتماد متجر السوبر ماركت.' :
          next == 'rejected' ? 'تم رفض طلب المتجر.' :
          next == 'suspended' ? 'تم إيقاف المتجر مؤقتًا.' : 'تمت إعادة تفعيل المتجر.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحديث حالة المتجر: $error')));
    } finally {
      if (mounted) setState(() => _busyIds.remove(id));
    }
  }

  Future<void> _editGlobalCommission() async {
    final controller = TextEditingController(text: _globalCommissionRate.toStringAsFixed(2));
    var enabled = _globalCommissionEnabled;
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) =>
        AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: const Text('عمولة السوبر ماركت العامة',
            style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تفعيل العمولة', style: TextStyle(color: DughryColors.inkText)),
              value: enabled,
              onChanged: (value) => setDialogState(() => enabled = value),
            ),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'النسبة المئوية %'),
            ),
            const SizedBox(height: 6),
            const Text('تُستخدم هذه النسبة افتراضيًا للمتاجر التي ليس لها نسبة خاصة.',
              style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('حفظ')),
          ],
        )),
    );
    final rate = double.tryParse(controller.text.trim().replaceAll(',', '.'));
    controller.dispose();
    if (save != true) return;
    if (rate == null || rate < 0 || rate > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل نسبة صحيحة من 0 إلى 100.')));
      return;
    }
    try {
      await _client.from('supermarket_commission_settings').update({
        'commission_enabled': enabled,
        'commission_rate': rate,
        'effective_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('singleton', true);
      await _load();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ العمولة العامة: $error')));
    }
  }

  Future<void> _editProviderCommission(Map<String, dynamic> account) async {
    final id = account['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final current = _providerCommissionRates[id];
    final controller = TextEditingController(
      text: ((current?['commission_rate'] as num?)?.toDouble() ?? _globalCommissionRate).toStringAsFixed(2));
    var enabled = current?['commission_enabled'] == true;
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) =>
        AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: Text('عمولة ${account['store_name']?.toString().trim().isNotEmpty == true ? account['store_name'] : account['full_name'] ?? 'المتجر'}',
            style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تفعيل النسبة الخاصة', style: TextStyle(color: DughryColors.inkText)),
              subtitle: const Text('عند إيقافها تُستخدم النسبة العامة.',
                style: TextStyle(color: DughryColors.inkText, fontSize: 10)),
              value: enabled,
              onChanged: (value) => setDialogState(() => enabled = value),
            ),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'النسبة الخاصة %'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('حفظ')),
          ],
        )),
    );
    final rate = double.tryParse(controller.text.trim().replaceAll(',', '.'));
    controller.dispose();
    if (save != true) return;
    if (rate == null || rate < 0 || rate > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل نسبة صحيحة من 0 إلى 100.')));
      return;
    }
    try {
      await _client.from('supermarket_provider_commission_rates').upsert({
        'provider_id': id,
        'commission_enabled': enabled,
        'commission_rate': rate,
        'effective_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'provider_id');
      await _load();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ عمولة المتجر: $error')));
    }
  }

  Future<void> _showCatalog(Map<String, dynamic> account) async {
    final id = account['id']?.toString() ?? '';
    if (id.isEmpty) return;
    try {
      final rows = await _client.from('provider_catalog_items')
          .select('id,name,description,price,unit_label,status,created_at')
          .eq('provider_id', id)
          .eq('category_key', 'supermarkets')
          .order('created_at', ascending: false);
      if (!mounted) return;
      final items = (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
      final available = items.where((item) =>
          item['status'] == 'active' && ((item['price'] as num?)?.toDouble() ?? 0) > 0).length;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: DughryColors.beigeSurface,
        builder: (sheetContext) => SafeArea(
          child: FractionallySizedBox(
            heightFactor: 0.86,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Expanded(child: Text('منتجات المتجر وأسعاره',
                    style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900, fontSize: 16))),
                  IconButton(onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close, color: DughryColors.inkText)),
                ]),
                Text(account['store_name']?.toString().trim().isNotEmpty == true
                    ? account['store_name'].toString()
                    : account['full_name']?.toString() ?? 'متجر بدون اسم',
                  style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
                Text('إجمالي الأصناف: ${items.length} • المتاح للبيع: $available',
                  style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
                const Divider(),
                Expanded(child: items.isEmpty
                  ? const Center(child: Text('لم يضف المتجر منتجات حتى الآن.',
                      style: TextStyle(color: DughryColors.inkText)))
                  : ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (_, index) {
                        final item = items[index];
                        final price = (item['price'] as num?)?.toDouble() ?? 0;
                        final active = item['status'] == 'active' && price > 0;
                        return ListTile(
                          dense: true,
                          title: Text(item['name']?.toString() ?? 'منتج',
                            style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
                          subtitle: Text(item['description']?.toString() ?? '',
                            style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                          trailing: Text(active ? '${price.toStringAsFixed(2)} ج.م' : 'غير متوفر',
                            style: TextStyle(color: active ? const Color(0xFF287A58) : Colors.deepOrange,
                              fontSize: 10, fontWeight: FontWeight.w800)),
                        );
                      },
                    )),
              ]),
            ),
          ),
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحميل منتجات المتجر: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Padding(
      padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator()));
    if (_error != null) return Column(children: [
      Text(_error!, style: const TextStyle(color: DughryColors.crimsonRed)),
      TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
    ]);
    final query = _search.text.trim().toLowerCase();
    final filtered = _accounts.where((account) {
      final name = (account['full_name'] ?? '').toString().toLowerCase();
      final storeName = (account['store_name'] ?? '').toString().toLowerCase();
      final phone = (account['phone'] ?? '').toString().toLowerCase();
      final status = account['status']?.toString() ?? '';
      final matchesStatus = _status == 'الكل' ||
          (_status == 'نشط' && status == 'active') ||
          (_status == 'موقوف' && status == 'suspended') ||
          (_status == 'معلق' && (status == 'pending' || status == 'pendingAdmin')) ||
          (_status == 'مرفوض' && status == 'rejected');
      return matchesStatus && (query.isEmpty || name.contains(query) ||
          storeName.contains(query) || phone.contains(query));
    }).toList();
    final active = _accounts.where((a) => a['status'] == 'active').length;
    final pending = _accounts.where((a) =>
        a['status'] == 'pending' || a['status'] == 'pendingAdmin').length;
    final suspended = _accounts.where((a) => a['status'] == 'suspended').length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: _adminCountCard('كل المتاجر', _accounts.length)),
        const SizedBox(width: 6),
        Expanded(child: _adminCountCard('نشطة', active)),
        const SizedBox(width: 6),
        Expanded(child: _adminCountCard('معلقة', pending)),
        const SizedBox(width: 6),
        Expanded(child: _adminCountCard('موقوفة', suspended)),
      ]),
      const SizedBox(height: 14),
      Card(
        color: DughryColors.beigeSurface,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('إعدادات عمولة السوبر ماركت',
              style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 14)),
            const SizedBox(height: 5),
            Text('العمولة العامة: ${_globalCommissionRate.toStringAsFixed(2)}% • ${_globalCommissionEnabled ? 'مفعّلة' : 'متوقفة'}',
              style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
            Align(alignment: Alignment.centerRight,
              child: TextButton.icon(onPressed: _editGlobalCommission,
                icon: const Icon(Icons.percent), label: const Text('تعديل النسبة العامة'))),
            const Divider(),
            const Text('آخر تغييرات النسب',
              style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800, fontSize: 11)),
            if (_commissionHistory.isEmpty)
              const Text('لا توجد تغييرات مسجلة بعد.',
                style: TextStyle(color: DughryColors.inkText, fontSize: 10)),
            ..._commissionHistory.take(5).map((entry) {
              final providerId = entry['provider_id']?.toString();
              final provider = _accounts.where((a) => a['id']?.toString() == providerId).toList();
              final label = entry['scope'] == 'global' ? 'النسبة العامة' :
                (provider.isEmpty ? 'متجر' :
            provider.first['store_name']?.toString().trim().isNotEmpty == true
                ? provider.first['store_name'].toString()
                : provider.first['full_name']?.toString() ?? 'متجر');
              final date = DateTime.tryParse(entry['changed_at']?.toString() ?? '')?.toLocal();
              return Text('$label • ${entry['commission_rate']}% • ${entry['commission_enabled'] == true ? 'مفعّلة' : 'متوقفة'} • ${date?.toString().substring(0, 16) ?? '—'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10));
            }),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Text('طلبات السوبر ماركت ومتابعة المبيعات',
        style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 14)),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(child: _adminCountCard('الطلبات', _orders.length)),
        const SizedBox(width: 6),
        Expanded(child: _adminMoneyCard('قيمة الطلبات', _orders.fold<double>(0, (sum, order) => sum + ((order['total_amount'] as num?)?.toDouble() ?? 0)))),
        const SizedBox(width: 6),
        Expanded(child: _adminMoneyCard('عمولة مسجلة', _orders.fold<double>(0, (sum, order) => sum + ((order['commission_amount'] as num?)?.toDouble() ?? 0)))),
      ]),
      if (_ordersError != null)
        Padding(padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(_ordersError!, style: const TextStyle(color: DughryColors.crimsonRed, fontSize: 10))),
      if (_orders.isEmpty && _ordersError == null)
        const Padding(padding: EdgeInsets.all(10),
          child: Text('لا توجد طلبات مرتبطة بمتاجر السوبر ماركت حتى الآن.',
            style: TextStyle(color: DughryColors.inkText, fontSize: 11))),
      ..._orders.take(30).map((order) {
        final providerId = order['assigned_provider_id']?.toString() ?? '';
        final providerMatches = _accounts.where((account) => account['id']?.toString() == providerId).toList();
        final providerName = providerMatches.isEmpty ? '—' :
            (providerMatches.first['store_name']?.toString().trim().isNotEmpty == true
                ? providerMatches.first['store_name']
                : providerMatches.first['full_name'] ?? '—');
        final items = (order['customer_order_items'] as List? ?? const [])
            .map((item) => Map<String, dynamic>.from(item as Map)).toList();
        final itemSummary = items.map((item) =>
          '${item['product_name'] ?? 'منتج'} × ${item['quantity'] ?? 1}').join('، ');
        final total = (order['total_amount'] as num?)?.toDouble() ?? 0;
        final created = DateTime.tryParse(order['created_at']?.toString() ?? '')?.toLocal();
        return Card(
          color: DughryColors.beigeSurface,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('طلب ${order['order_id'] ?? '—'}',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900))),
                Text('${total.toStringAsFixed(2)} ج.م',
                  style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
              ]),
              Text('المتجر: ${providerName} • ${order['status_text'] ?? '—'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              Text('العميل: ${order['customer_full_name'] ?? '—'} • ${order['customer_phone'] ?? '—'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              Text('الأصناف: ${itemSummary.isEmpty ? (order['summary_text'] ?? '—') : itemSummary}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              Text('العنوان: ${order['address_text'] ?? '—'} • ${order['governorate_ar'] ?? '—'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              Text('الدفع: ${order['payment_status'] ?? '—'} • تأكيد العميل: ${order['customer_paid_at'] == null ? 'لا' : 'نعم'} • تأكيد المتجر: ${order['merchant_paid_at'] == null ? 'لا' : 'نعم'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              Text('عمولة الطلب المسجلة: ${((order['commission_amount'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)} ج.م • ${created?.toString().substring(0, 16) ?? '—'}',
                style: const TextStyle(color: DughryColors.goldBright, fontSize: 10, fontWeight: FontWeight.w800)),
            ]),
          ),
        );
      }),
      const Divider(height: 20),
      Card(
        color: DughryColors.beigeSurface,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('السجل المالي المستقل للسوبر ماركت',
              style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 13)),
            Row(children: [
              Expanded(child: _adminCountCard('عمليات مكتملة', _commissionLedger.length)),
              const SizedBox(width: 6),
              Expanded(child: _adminMoneyCard('إجمالي العمولة', _commissionLedger.fold<double>(0,
                (sum, row) => sum + ((row['commission_amount'] as num?)?.toDouble() ?? 0)))),
            ]),
            if (_commissionLedger.isEmpty)
              const Padding(padding: EdgeInsets.all(8),
                child: Text('سيظهر هنا سجل العمولة بعد اكتمال الطلب وتأكيد الدفع والاستلام.',
                  style: TextStyle(color: DughryColors.inkText, fontSize: 10))),
            ..._commissionLedger.take(20).map((entry) {
              final date = DateTime.tryParse(entry['completed_at']?.toString() ?? '')?.toLocal();
              final amount = (entry['commission_amount'] as num?)?.toDouble() ?? 0;
              final total = (entry['order_total'] as num?)?.toDouble() ?? 0;
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('طلب ${entry['order_id'] ?? '—'} • ${entry['provider_name'] ?? 'متجر'}',
                  style: const TextStyle(color: DughryColors.inkText, fontSize: 11, fontWeight: FontWeight.w800)),
                subtitle: Text('قيمة الطلب ${total.toStringAsFixed(2)} ج.م • نسبة ${entry['commission_rate'] ?? 0}% • ${date?.toString().substring(0, 16) ?? '—'}',
                  style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
                trailing: Text('${amount.toStringAsFixed(2)} ج.م',
                  style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 10)),
              );
            }),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      const SizedBox(height: 4),
      TextField(
        controller: _search,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'ابحث باسم المتجر أو رقم الهاتف',
          filled: true,
          fillColor: DughryColors.beigeSurface,
        ),
      ),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        value: _status,
        decoration: const InputDecoration(labelText: 'حالة المتجر'),
        items: ['الكل','نشط','معلق','موقوف','مرفوض']
            .map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
        onChanged: (value) => setState(() => _status = value ?? 'الكل'),
      ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: Text('نتائج البحث: ${filtered.length}',
          style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800))),
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh, color: DughryColors.goldBright)),
      ]),
      if (filtered.isEmpty)
        const Padding(padding: EdgeInsets.all(14),
          child: Text('لا توجد متاجر مطابقة.', style: TextStyle(color: DughryColors.inkText))),
      ...filtered.map((account) {
        final id = account['id']?.toString() ?? '';
        final status = account['status']?.toString() ?? 'pending';
        final busy = _busyIds.contains(id);
        return Card(
          color: DughryColors.beigeSurface,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(
                  account['store_name']?.toString().trim().isNotEmpty == true
                      ? account['store_name'].toString()
                      : account['full_name']?.toString() ?? 'متجر بدون اسم',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900))),
                Text(_statusLabel(status), style: TextStyle(
                  color: status == 'active' ? const Color(0xFF287A58) :
                    status == 'suspended' ? Colors.deepOrange : DughryColors.goldBright,
                  fontSize: 10, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 4),
              Text('صاحب المتجر: ${account['full_name'] ?? '—'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              Text('الهاتف: ${account['phone'] ?? '—'} • ${account['governorate_ar'] ?? '—'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
              Text('العنوان: ${account['address_or_center'] ?? '—'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              Wrap(spacing: 4, children: [
                TextButton(onPressed: () => _showCatalog(account),
                  child: const Text('عرض المنتجات والأسعار')),
                TextButton(onPressed: () => _editProviderCommission(account),
                  child: Text(_providerCommissionRates.containsKey(id) ? 'تعديل عمولة المتجر' : 'تحديد عمولة خاصة')),
                if (status != 'active' && status != 'rejected')
                  TextButton(onPressed: busy ? null : () => _setStatus(account, 'active'),
                    child: const Text('اعتماد / تفعيل')),
                if (status == 'active')
                  TextButton(onPressed: busy ? null : () => _setStatus(account, 'suspended'),
                    child: const Text('إيقاف مؤقت')),
                if (status == 'suspended')
                  TextButton(onPressed: busy ? null : () => _setStatus(account, 'active'),
                    child: const Text('إعادة تفعيل')),
                if (status == 'pending')
                  TextButton(onPressed: busy ? null : () => _setStatus(account, 'rejected'),
                    child: const Text('رفض الطلب', style: TextStyle(color: DughryColors.crimsonRed))),
                if (busy) const SizedBox(width: 16, height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2)),
              ]),
            ]),
          ),
        );
      }),
    ]);
  }

  Widget _adminMoneyCard(String title, double value) => Container(
    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
    decoration: BoxDecoration(
      color: DughryColors.beigeSurface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: DughryColors.borderSubtle),
    ),
    child: Column(children: [
      Text(value.toStringAsFixed(2), style: const TextStyle(
        color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 14)),
      Text(title, textAlign: TextAlign.center,
        style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
    ]),
  );

  Widget _adminCountCard(String title, int value) => Container(
    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
    decoration: BoxDecoration(
      color: DughryColors.beigeSurface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: DughryColors.borderSubtle),
    ),
    child: Column(children: [
      Text(value.toString(), style: const TextStyle(
        color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 18)),
      Text(title, textAlign: TextAlign.center,
        style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
    ]),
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
      if (widget.categoryId != 'lawyers') {
        return SizedBox(width: widget.size, height: widget.size);
      }
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(colors: [Colors.white, DughryColors.beigeRaised]),
          border: Border.all(color: DughryColors.goldMuted.withValues(alpha: 0.52)),
        ),
        child: const Icon(Icons.gavel_rounded, color: DughryColors.royalNavyMid),
      );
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
    // Circular ivory bezel, raised shadow and the same gentle bounce for every category.
    final framed = Container(
      width: widget.size,
      height: widget.size,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, DughryColors.beigeSurface, DughryColors.beigeRaised],
        ),
        border: Border.all(color: DughryColors.goldMuted.withValues(alpha: 0.52), width: 1),
        boxShadow: const [
          BoxShadow(color: Color(0x33172A42), blurRadius: 11, offset: Offset(0, 5)),
          BoxShadow(color: Colors.white, blurRadius: 3, offset: Offset(-1, -1)),
        ],
      ),
      child: ClipOval(child: crop),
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
