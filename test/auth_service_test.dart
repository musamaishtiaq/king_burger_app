import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/models/auth/auth_models.dart';
import 'package:king_burger_app/models/device/app_mode.dart';
import 'package:king_burger_app/services/auth_service.dart';

void main() {
  group('AuthService.needsOwnerLoginForLaunch', () {
    test('primary mode requires login even when not subscribed', () {
      expect(
        AuthService.instance.needsOwnerLoginForLaunch(
          isSubscribed: false,
          appMode: AppMode.primary,
        ),
        isTrue,
      );
    });

    test('secondary mode skips owner login', () {
      expect(
        AuthService.instance.needsOwnerLoginForLaunch(
          isSubscribed: true,
          appMode: AppMode.secondary,
        ),
        isFalse,
      );
    });

    test('display mode skips owner login', () {
      expect(
        AuthService.instance.needsOwnerLoginForLaunch(
          isSubscribed: true,
          appMode: AppMode.display,
        ),
        isFalse,
      );
    });

    test('unconfigured mode skips owner login', () {
      expect(
        AuthService.instance.needsOwnerLoginForLaunch(
          isSubscribed: true,
          appMode: AppMode.none,
        ),
        isFalse,
      );
    });

    test('primary mode requires owner session when subscribed', () {
      expect(
        AuthService.instance.needsOwnerLoginForLaunch(
          isSubscribed: true,
          appMode: AppMode.primary,
        ),
        isTrue,
      );
    });
  });

  group('ShopProfile', () {
    test('isSubscriptionActive for trial and active', () {
      expect(
        ShopProfile(
          shopId: '1',
          name: 'Test',
          subscriptionStatus: 'trial',
        ).isSubscriptionActive,
        isTrue,
      );
      expect(
        ShopProfile(
          shopId: '1',
          name: 'Test',
          subscriptionStatus: 'expired',
        ).isSubscriptionActive,
        isFalse,
      );
    });
  });
}
