import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/api/api_exception.dart';
import 'package:king_burger_app/models/menu/menu_snapshot.dart';
import 'package:king_burger_app/services/menu_sync_service.dart';

void main() {
  group('isRetryableMenuPullError', () {
    test('retries EF transient failure messages on 4xx', () {
      expect(
        isRetryableMenuPullError(
          ApiException(
            message:
                'An exception has been raised that is likely due to a transient failure.',
            statusCode: 400,
          ),
        ),
        isTrue,
      );
    });

    test('retries 5xx responses', () {
      expect(
        isRetryableMenuPullError(
          ApiException(message: 'Server error', statusCode: 503),
        ),
        isTrue,
      );
    });

    test('does not retry 401', () {
      expect(
        isRetryableMenuPullError(
          ApiException(message: 'Unauthorized', statusCode: 401),
        ),
        isFalse,
      );
    });

    test('does not retry 403 FORBIDDEN', () {
      expect(
        isRetryableMenuPullError(
          ApiException(
            message: 'You do not have access to this shop.',
            statusCode: 403,
            code: 'FORBIDDEN',
          ),
        ),
        isFalse,
      );
    });

    test('retries MENU_LOAD_FAILED on 503', () {
      expect(
        isRetryableMenuPullError(
          ApiException(
            message: 'Could not load menu. Please try again.',
            statusCode: 503,
            code: 'MENU_LOAD_FAILED',
          ),
        ),
        isTrue,
      );
    });

    test('retries generic network errors', () {
      expect(isRetryableMenuPullError(Exception('SocketException')), isTrue);
    });
  });

  group('formatMenuPullErrorMessage', () {
    test('uses MENU_LOAD_FAILED message from API', () {
      expect(
        formatMenuPullErrorMessage(
          ApiException(
            message: 'Could not load menu. Please try again.',
            statusCode: 503,
            code: 'MENU_LOAD_FAILED',
          ),
        ),
        'Could not load menu. Please try again.',
      );
    });

    test('maps transient failure to friendly text', () {
      expect(
        formatMenuPullErrorMessage(
          ApiException(
            message:
                'An exception has been raised that is likely due to a transient failure.',
            statusCode: 500,
          ),
        ),
        contains('Could not load menu'),
      );
    });

    test('keeps normal API messages', () {
      expect(
        formatMenuPullErrorMessage(
          ApiException(message: 'Menu not found', statusCode: 404),
        ),
        'Menu not found',
      );
    });
  });

  group('shouldSeedLocalMenuToServer', () {
    test('returns true when menu version is zero', () {
      expect(
        shouldSeedLocalMenuToServer(
          menuVersion: 0,
          categoryCount: 5,
          productCount: 10,
        ),
        isTrue,
      );
    });

    test('returns true when version is non-zero but menu is empty', () {
      expect(
        shouldSeedLocalMenuToServer(
          menuVersion: 1,
          categoryCount: 0,
          productCount: 0,
        ),
        isTrue,
      );
    });

    test('returns false when server already has categories', () {
      expect(
        shouldSeedLocalMenuToServer(
          menuVersion: 1,
          categoryCount: 2,
          productCount: 0,
        ),
        isFalse,
      );
    });

    test('returns false when server already has products', () {
      expect(
        shouldSeedLocalMenuToServer(
          menuVersion: 13,
          categoryCount: 0,
          productCount: 4,
        ),
        isFalse,
      );
    });
  });

  group('menu retry backoff', () {
    test('caps menu pull delay at 8 seconds', () {
      expect(menuPullRetryDelayMs(1), 1000);
      expect(menuPullRetryDelayMs(2), 2000);
      expect(menuPullRetryDelayMs(3), 4000);
      expect(menuPullRetryDelayMs(4), 8000);
      expect(menuPullRetryDelayMs(10), 8000);
    });

    test('version probe delays follow API guide', () {
      expect(menuVersionProbeDelayMs(0), 500);
      expect(menuVersionProbeDelayMs(1), 1000);
      expect(menuVersionProbeDelayMs(2), 2000);
    });
  });

  group('MenuSnapshot', () {
    test('fromJson parses unchanged flag', () {
      final snapshot = MenuSnapshot.fromJson({
        'version': 5,
        'unchanged': true,
        'categories': [],
        'products': [],
      });
      expect(snapshot.unchanged, isTrue);
      expect(snapshot.categories, isEmpty);
    });

    test('fromJson parses categories and deal products', () {
      final snapshot = MenuSnapshot.fromJson({
        'version': 13,
        'categories': [
          {
            'categoryId': 'cat-1',
            'name': 'Burgers',
            'displayOrder': 1,
            'isActive': true,
          },
        ],
        'products': [
          {
            'productId': 'prod-1',
            'categoryId': 'cat-1',
            'name': 'Zinger',
            'price': 450,
            'isDeal': true,
            'dealComponents': [
              {'productId': 'prod-2', 'quantity': 2},
            ],
          },
        ],
      });

      expect(snapshot.version, 13);
      expect(snapshot.categories.first.name, 'Burgers');
      expect(snapshot.products.first.isDeal, isTrue);
      expect(snapshot.products.first.dealComponents?.first.quantity, 2);
    });

    test('create responses accept id fallback field names', () {
      expect(
        CategoryCreateResponse.fromJson({'id': 'cat-uuid'}).categoryId,
        'cat-uuid',
      );
      expect(
        ProductCreateResponse.fromJson({'id': 'prod-uuid'}).productId,
        'prod-uuid',
      );
    });
  });
}
