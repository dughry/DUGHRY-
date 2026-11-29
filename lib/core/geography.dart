part of dughry;

class DughryGeoDivision {
  final String id;
  final int level;
  final String levelNameAr;
  final String nameAr;
  final String nameEn;
  final String governorateId;
  final String? parentId;
  final double? latitude;
  final double? longitude;

  const DughryGeoDivision({
    required this.id, required this.level, required this.levelNameAr,
    required this.nameAr, required this.nameEn, required this.governorateId,
    this.parentId, this.latitude, this.longitude,
  });

  factory DughryGeoDivision.fromJson(Map<String, dynamic> json) {
    final ancestors = (json['ancestors'] as List<dynamic>? ?? const []);
    final parent = json['parent'] as Map<String, dynamic>?;
    final level = (json['level'] as num?)?.toInt() ?? 1;
    final geo = json['geo'] as Map<String, dynamic>? ?? const {};
    final name = json['name'] as Map<String, dynamic>? ?? const {};
    final levelName = json['level_name'] as Map<String, dynamic>? ?? const {};
    final governorateId = level == 1
        ? (json['id'] as String? ?? '')
        : ancestors.isNotEmpty
            ? ((ancestors.first as Map<String, dynamic>)['id'] as String? ?? '')
            : (parent?['id'] as String? ?? '');
    return DughryGeoDivision(
      id: json['id'] as String? ?? '',
      level: level,
      levelNameAr: levelName['local'] as String? ?? '',
      nameAr: name['local'] as String? ?? '',
      nameEn: name['en'] as String? ?? '',
      governorateId: governorateId,
      parentId: parent?['id'] as String?,
      latitude: double.tryParse(geo['lat']?.toString() ?? ''),
      longitude: double.tryParse(geo['lon']?.toString() ?? ''),
    );
  }
}

class DughryGeoCatalog {
  static const Map<String, String> legacyGovernorateIds = {
    'cairo': 'EG01', 'giza': 'EG21', 'alexandria': 'EG02',
    'qalyubia': 'EG14', 'sharqia': 'EG13', 'dakahlia': 'EG12',
    'gharbia': 'EG16', 'monufia': 'EG17', 'beheira': 'EG18',
    'kafr_el_sheikh': 'EG15', 'damietta': 'EG11', 'port_said': 'EG03',
    'ismailia': 'EG19', 'suez': 'EG04', 'north_sinai': 'EG34',
    'south_sinai': 'EG35', 'new_valley': 'EG32', 'matrouh': 'EG33',
    'fayoum': 'EG23', 'beni_suef': 'EG22', 'minya': 'EG24',
    'assiut': 'EG25', 'sohag': 'EG26', 'qena': 'EG27',
    'luxor': 'EG29', 'aswan': 'EG28', 'red_sea': 'EG31',
  };

  static final List<DughryGeoDivision> governorates = [];
  static final List<DughryGeoDivision> districts = [];
  static final List<DughryGeoDivision> shiyakhas = [];
  static bool isLoaded = false;

  static const List<String> _shiyakhaAssets = [
    'assets/data/egypt_shiyakhas_batch_01.json',
    'assets/data/egypt_shiyakhas_batch_02.json',
    'assets/data/egypt_shiyakhas_batch_03.json',
    'assets/data/egypt_shiyakhas_batch_04.json',
    'assets/data/egypt_shiyakhas_batch_05.json',
    'assets/data/egypt_shiyakhas_batch_06.json',
    'assets/data/egypt_shiyakhas_batch_07.json',
    'assets/data/egypt_shiyakhas_batch_08.json',
    'assets/data/egypt_shiyakhas_batch_09.json',
    'assets/data/egypt_shiyakhas_batch_10.json',
    'assets/data/egypt_shiyakhas_batch_11.json',
    'assets/data/egypt_shiyakhas_batch_12.json',
    'assets/data/egypt_shiyakhas_batch_13.json',
    'assets/data/egypt_shiyakhas_batch_14.json',
    'assets/data/egypt_shiyakhas_batch_15.json',
    'assets/data/egypt_shiyakhas_batch_16.json',
    'assets/data/egypt_shiyakhas_batch_17.json',
    'assets/data/egypt_shiyakhas_batch_18.json',
    'assets/data/egypt_shiyakhas_batch_19.json',
    'assets/data/egypt_shiyakhas_batch_20.json',
    'assets/data/egypt_shiyakhas_batch_21.json',
  ];

  static Future<void> restore() async {
    if (isLoaded) return;
    final govRaw = jsonDecode(await rootBundle.loadString('assets/data/egypt_governorates.json')) as List;
    final districtRaw = jsonDecode(await rootBundle.loadString('assets/data/egypt_districts.json')) as List;
    governorates
      ..clear()
      ..addAll(govRaw.map((v) => DughryGeoDivision.fromJson(Map<String, dynamic>.from(v as Map))));
    districts
      ..clear()
      ..addAll(districtRaw.map((v) => DughryGeoDivision.fromJson(Map<String, dynamic>.from(v as Map))));
    shiyakhas.clear();
    for (final asset in _shiyakhaAssets) {
      final raw = jsonDecode(await rootBundle.loadString(asset)) as List;
      shiyakhas.addAll(raw.map((v) => DughryGeoDivision.fromJson(Map<String, dynamic>.from(v as Map))));
    }
    isLoaded = true;
  }

  static String? sourceGovernorateId(String legacyId) => legacyGovernorateIds[legacyId];

  static List<DughryGeoDivision> districtsForGovernorate(String legacyId) {
    final sourceId = sourceGovernorateId(legacyId);
    if (sourceId == null) return [];
    return districts.where((v) => v.governorateId == sourceId).toList()
      ..sort((a, b) => a.nameAr.compareTo(b.nameAr));
  }

  static List<DughryGeoDivision> shiyakhasForDistrict(String districtId) =>
      shiyakhas.where((v) => v.parentId == districtId).toList()
        ..sort((a, b) => a.nameAr.compareTo(b.nameAr));

  static DughryGeoDivision? findDistrict(String id) {
    for (final item in districts) {
      if (item.id == id) return item;
    }
    return null;
  }
}
