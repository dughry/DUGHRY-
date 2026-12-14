import 'package:flutter_test/flutter_test.dart';
import 'package:dughry/main.dart';

void main() {
  group('DUGHRY product department roles', () {
    test('each product department resolves to its own category', () {
      expect(UserRoleType.electricalApplianceShopOwner.categoryKey, 'electrical_appliances');
      expect(UserRoleType.sparePartsShopOwner.categoryKey, 'spare_parts');
      expect(UserRoleType.homeToolsShopOwner.categoryKey, 'home_tools');
    });

    test('provider records resolve independently from merchant storage role', () {
      expect(
        UserRoleType.fromProviderRecord(
          providerType: 'electricalApplianceShopOwner',
          storedRole: 'merchant',
          categoryKey: 'electrical_appliances',
        ),
        UserRoleType.electricalApplianceShopOwner,
      );
      expect(
        UserRoleType.fromProviderRecord(
          providerType: 'sparePartsShopOwner',
          storedRole: 'merchant',
          categoryKey: 'spare_parts',
        ),
        UserRoleType.sparePartsShopOwner,
      );
      expect(
        UserRoleType.fromProviderRecord(
          providerType: 'homeToolsShopOwner',
          storedRole: 'merchant',
          categoryKey: 'home_tools',
        ),
        UserRoleType.homeToolsShopOwner,
      );
    });

    test('all three departments remain separate customer catalog categories', () {
      final categoryIds = DughryAppStateStore.categories.map((category) => category.id).toSet();
      expect(categoryIds, containsAll({
        'electrical_appliances',
        'spare_parts',
        'home_tools',
      }));
    });
  });
}
