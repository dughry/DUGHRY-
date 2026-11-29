part of dughry;

class _DughryHomeShowcase extends StatefulWidget {
  final GovernorateItem gov;
  final String? selectedCategoryId;
  final ValueChanged<String> onSelectCategory;
  final ValueChanged<DughryCatalogProduct> onAddToCart;

  const _DughryHomeShowcase({
    required this.gov,
    required this.selectedCategoryId,
    required this.onSelectCategory,
    required this.onAddToCart,
  });

  @override
  State<_DughryHomeShowcase> createState() => _DughryHomeShowcaseState();
}

class _DughryHomeShowcaseState extends State<_DughryHomeShowcase> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  static const Map<String, int> _categoryAssets = {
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

  static const List<String> _categoryOrder = [
    'hotels', 'doctor_booking', 'transport', 'home_tools', 'technicians',
    'spare_parts', 'electrical_appliances', 'clothing', 'restaurants', 'open_market',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final areaAvailable = DughryLocationStore.isCurrentAreaAvailable;
    final normalizedQuery = _query.trim().toLowerCase();
    final categories = DughryAppStateStore.categories
        .where((c) => normalizedQuery.isEmpty ||
            c.titleAr.toLowerCase().contains(normalizedQuery) ||
            c.groupType.toLowerCase().contains(normalizedQuery))
        .toList()
      ..sort((a, b) => _categoryOrder.indexOf(a.id).compareTo(_categoryOrder.indexOf(b.id)));
    final products = !areaAvailable
        ? <DughryCatalogProduct>[]
        : DughryAppStateStore.sampleProducts.where((p) =>
            p.governorateAr == widget.gov.nameAr &&
            (widget.selectedCategoryId == null || p.categoryId == widget.selectedCategoryId) &&
            (normalizedQuery.isEmpty || p.nameAr.toLowerCase().contains(normalizedQuery) ||
                p.categoryTitleAr.toLowerCase().contains(normalizedQuery))).toList();

    return Container(
      color: const Color(0xFF020B1B),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            width: double.infinity,
            height: 148,
            child: const _DughryAtlasCrop(left: 0, top: 0, sourceWidth: 240, sourceHeight: 79),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF9E9),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: const Color(0xFFD7A62B), width: 1.6),
                boxShadow: const [BoxShadow(color: Color(0x665D4717), blurRadius: 8, offset: Offset(0, 3))],
              ),
              child: Row(
                children: [
                  Container(
                    width: 48, height: 48,
                    margin: const EdgeInsetsDirectional.only(start: 3),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [Color(0xFFF6D66B), Color(0xFFB77A08)]),
                    ),
                    child: const Icon(Icons.search_rounded, color: Colors.white, size: 29),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v),
                      textAlign: TextAlign.center,
                      textInputAction: TextInputAction.search,
                      style: const TextStyle(color: Color(0xFF252525), fontWeight: FontWeight.w700),
                      decoration: const InputDecoration(
                        hintText: 'ابحث عن ما تحتاجه في دوجري...',
                        hintStyle: TextStyle(color: Color(0xFF55545A), fontSize: 14, fontWeight: FontWeight.w700),
                        border: InputBorder.none,
                        isCollapsed: true,
                      ),
                    ),
                  ),
                  Container(width: 1, height: 34, color: const Color(0xFFB7A98B)),
                  IconButton(
                    onPressed: () => FocusScope.of(context).unfocus(),
                    icon: const Icon(Icons.tune_rounded, color: Color(0xFFB27B13), size: 27),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(23),
              child: AspectRatio(
                aspectRatio: 981 / 304,
                child: const _DughryAtlasCrop(left: 0, top: 79, sourceWidth: 240, sourceHeight: 74.5),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: categories.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5,
                crossAxisSpacing: 6,
                mainAxisSpacing: 9,
                childAspectRatio: 0.76,
              ),
              itemBuilder: (context, index) {
                final category = categories[index];
                return _DughryAnimatedCategoryTile(
                  category: category,
                  atlasIndex: _categoryAssets[category.id]!,
                  selected: widget.selectedCategoryId == category.id,
                  onTap: () => widget.onSelectCategory(category.id),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text('العروض والخدمات المتاحة',
                    style: TextStyle(color: Color(0xFFFFD66B), fontSize: 16, fontWeight: FontWeight.w800)),
                ),
                if (widget.selectedCategoryId != null || _query.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                      if (widget.selectedCategoryId != null) widget.onSelectCategory(widget.selectedCategoryId!);
                    },
                    child: const Text('عرض الكل', style: TextStyle(color: Color(0xFFFFD66B))),
                  ),
              ],
            ),
          ),
          if (products.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              child: Text(
                _query.isNotEmpty ? 'لا توجد نتائج مطابقة حالياً.' :
                areaAvailable ? 'لا توجد عروض مسجلة في هذا القسم حالياً.' :
                'دوجري سيصل إلى منطقتك قريباً. يمكنك تصفح الأقسام الآن.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: DughryColors.textSecondary),
              ),
            ),
          ...products.map((product) => Card(
            color: DughryColors.royalNavyCard,
            margin: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: ListTile(
              contentPadding: const EdgeInsets.all(12),
              leading: const CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(Icons.shopping_bag_rounded, color: DughryColors.royalNavyMid),
              ),
              title: Text(product.nameAr, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: Text(
                '${product.categoryTitleAr} • ${product.governorateAr} • ${product.unitLabel}\n${product.price.toStringAsFixed(0)} ج.م (${product.badge})',
                style: const TextStyle(color: DughryColors.textSecondary, fontSize: 12),
              ),
              isThreeLine: true,
              trailing: ElevatedButton(
                onPressed: () => widget.onAddToCart(product),
                child: const Text('إضافة'),
              ),
            ),
          )),
          const SizedBox(height: 18),
        ],
      ),
    );
  }
}

class _DughryAnimatedCategoryTile extends StatefulWidget {
  final DughryCategoryItem category;
  final int atlasIndex;
  final bool selected;
  final VoidCallback onTap;

  const _DughryAnimatedCategoryTile({
    required this.category,
    required this.atlasIndex,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_DughryAnimatedCategoryTile> createState() => _DughryAnimatedCategoryTileState();
}

class _DughryAnimatedCategoryTileState extends State<_DughryAnimatedCategoryTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _float;
  late final Animation<double> _tilt;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 1750 + widget.category.id.length * 65),
    )..repeat(reverse: true);
    _float = Tween<double>(begin: -2.2, end: 2.2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
    _tilt = Tween<double>(begin: -0.025, end: 0.025).animate(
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
    return Material(
      color: const Color(0xFF061329),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(22),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.fromLTRB(3, 6, 3, 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: widget.selected ? const Color(0xFFFFE08A) : const Color(0xFFD7AC3B),
              width: widget.selected ? 2.1 : 1.5,
            ),
            gradient: const LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0xFF142849), Color(0xFF020916)],
            ),
            boxShadow: const [BoxShadow(color: Color(0x332B1D00), blurRadius: 7, offset: Offset(0, 3))],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, _float.value),
                    child: Transform.rotate(angle: _tilt.value, child: child),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: _DughryAtlasCrop(
                      left: (widget.atlasIndex % 5) * 48.0,
                      top: 153.5 + (widget.atlasIndex ~/ 5) * 40.0,
                      sourceWidth: 48,
                      sourceHeight: 40,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                widget.category.titleAr,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 10.5, height: 1.05, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _DughryAtlasCrop extends StatelessWidget {
  final double left;
  final double top;
  final double sourceWidth;
  final double sourceHeight;

  const _DughryAtlasCrop({
    required this.left,
    required this.top,
    required this.sourceWidth,
    required this.sourceHeight,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: sourceWidth / sourceHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = constraints.maxWidth / sourceWidth;
          return ClipRect(
            child: Stack(
              children: [
                Positioned(
                  left: -left * scale,
                  top: -top * scale,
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
  }
}
