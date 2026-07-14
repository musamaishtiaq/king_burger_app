import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/models/device/app_mode.dart';
import 'package:king_burger_app/services/auth_session_service.dart';
import 'package:king_burger_app/services/paired_device_session_service.dart';

void main() {
  group('hasPairedDeviceCloudSession', () {
    test('returns true for secondary with device JWT', () {
      expect(
        hasPairedDeviceCloudSession(
          appMode: AppMode.secondary,
          hasDeviceSession: true,
          activeTokenKind: AuthTokenKind.device,
        ),
        isTrue,
      );
    });

    test('returns true for display with device JWT', () {
      expect(
        hasPairedDeviceCloudSession(
          appMode: AppMode.display,
          hasDeviceSession: true,
          activeTokenKind: AuthTokenKind.device,
        ),
        isTrue,
      );
    });

    test('returns false for primary owner session', () {
      expect(
        hasPairedDeviceCloudSession(
          appMode: AppMode.primary,
          hasDeviceSession: true,
          activeTokenKind: AuthTokenKind.owner,
        ),
        isFalse,
      );
    });

    test('returns false when device session is missing', () {
      expect(
        hasPairedDeviceCloudSession(
          appMode: AppMode.secondary,
          hasDeviceSession: false,
          activeTokenKind: AuthTokenKind.device,
        ),
        isFalse,
      );
    });
  });
}
