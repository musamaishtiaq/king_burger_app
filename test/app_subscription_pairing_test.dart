import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/models/category.dart';
import 'package:king_burger_app/models/product.dart';

bool hasUnsyncedLocalMenu({
  required List<Category> categories,
  required List<Product> products,
}) {
  final hasUnsyncedCategory = categories.any(
    (category) => category.serverId == null || category.serverId!.isEmpty,
  );
  final hasUnsyncedProduct = products.any(
    (product) => product.serverId == null || product.serverId!.isEmpty,
  );
  return hasUnsyncedCategory || hasUnsyncedProduct;
}

void main() {
  group('Local menu push detection', () {
    test('empty local menu is not unsynced', () {
      expect(
        hasUnsyncedLocalMenu(categories: const [], products: const []),
        isFalse,
      );
    });

    test('category without serverId is unsynced', () {
      expect(
        hasUnsyncedLocalMenu(
          categories: [
            Category(name: 'Burgers', isVisible: true),
          ],
          products: const [],
        ),
        isTrue,
      );
    });

    test('product without serverId is unsynced', () {
      expect(
        hasUnsyncedLocalMenu(
          categories: const [],
          products: [
            Product(
              name: 'Zinger',
              categoryId: 1,
              price: 450,
              info: '',
              isDeal: false,
              isVisible: true,
            ),
          ],
        ),
        isTrue,
      );
    });

    test('fully synced local menu is not unsynced', () {
      expect(
        hasUnsyncedLocalMenu(
          categories: [
            Category(
              id: 1,
              serverId: 'cat-1',
              name: 'Burgers',
              isVisible: true,
            ),
          ],
          products: [
            Product(
              id: 1,
              serverId: 'prod-1',
              name: 'Zinger',
              categoryId: 1,
              price: 450,
              info: '',
              isDeal: false,
              isVisible: true,
            ),
          ],
        ),
        isFalse,
      );
    });

    test('empty serverId string counts as unsynced', () {
      expect(
        hasUnsyncedLocalMenu(
          categories: [
            Category(
              id: 1,
              serverId: '',
              name: 'Burgers',
              isVisible: true,
            ),
          ],
          products: const [],
        ),
        isTrue,
      );
    });
  });
}
