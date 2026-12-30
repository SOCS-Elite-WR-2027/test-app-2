import 'package:permission_handler/permission_handler.dart';

class AppPermissionSnapshot {
  const AppPermissionSnapshot({
    required this.notifications,
    required this.foregroundLocation,
    required this.backgroundLocation,
  });

  final PermissionStatus notifications;
  final PermissionStatus foregroundLocation;
  final PermissionStatus backgroundLocation;

  bool get allGranted =>
      notifications.isGranted &&
      foregroundLocation.isGranted &&
      backgroundLocation.isGranted;
}

class AppPermissionService {
  Future<AppPermissionSnapshot> checkAll() async {
    try {
      final results = await Future.wait([
        Permission.notification.status,
        Permission.locationWhenInUse.status,
        Permission.locationAlways.status,
      ]);
      return AppPermissionSnapshot(
        notifications: results[0],
        foregroundLocation: results[1],
        backgroundLocation: results[2],
      );
    } catch (_) {
      return const AppPermissionSnapshot(
        notifications: PermissionStatus.denied,
        foregroundLocation: PermissionStatus.denied,
        backgroundLocation: PermissionStatus.denied,
      );
    }
  }

  Future<PermissionStatus> requestNotifications() async {
    try {
      return await Permission.notification.request();
    } catch (_) {
      return PermissionStatus.denied;
    }
  }

  /// Step 1 on Android: request foreground ("while using the app") location first.
  Future<PermissionStatus> requestForegroundLocation() async {
    try {
      return await Permission.locationWhenInUse.request();
    } catch (_) {
      return PermissionStatus.denied;
    }
  }

  /// Step 2 on Android: request background ("allow all the time") location separately.
  /// Never requests background location unless foreground location is already granted.
  Future<PermissionStatus> requestBackgroundLocation() async {
    try {
      final foreground = await Permission.locationWhenInUse.status;
      if (!foreground.isGranted) {
        return PermissionStatus.denied;
      }
      return await Permission.locationAlways.request();
    } catch (_) {
      return PermissionStatus.denied;
    }
  }

  Future<bool> openSettings() async {
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }
}
