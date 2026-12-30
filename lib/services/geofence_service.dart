import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:native_geofence/native_geofence.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/reminder.dart';
import 'notification_service.dart';

const String _kGeofenceCacheKey = 'geofence_reminder_cache';

@pragma('vm:entry-point')
Future<void> geofenceTriggeredCallback(GeofenceCallbackParams params) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final rawCache = prefs.getString(_kGeofenceCacheKey);
    final cache = rawCache != null
        ? Map<String, dynamic>.from(jsonDecode(rawCache) as Map)
        : <String, dynamic>{};

    await NotificationService.instance.initialize();

    for (final geofence in params.geofences) {
      final entry = cache[geofence.id] as Map<String, dynamic>?;
      final userId = entry?['userId'] as String? ?? '';
      final title = entry?['title'] as String? ?? 'Location Reminder';
      final placeName = entry?['placeName'] as String? ?? 'saved location';
      final isEnter = params.event == GeofenceEvent.enter;
      final body = isEnter
          ? 'You arrived at $placeName.'
          : 'You left $placeName.';

      await NotificationService.instance.showReminderNotification(
        reminderId: geofence.id,
        userId: userId,
        title: title,
        body: body,
      );
    }
  } catch (e) {
    debugPrint('Error in geofenceTriggeredCallback: $e');
  }
}

class GeofenceService {
  GeofenceService._();

  static final GeofenceService instance = GeofenceService._();

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await NativeGeofenceManager.instance.initialize();
      _initialized = true;
    } catch (e) {
      debugPrint('Geofence initialization failed: $e');
    }
  }

  Future<void> _cacheReminder(Reminder reminder) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kGeofenceCacheKey);
      final cache = raw != null
          ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
          : <String, dynamic>{};

      cache[reminder.id] = {
        'userId': reminder.userId,
        'title': reminder.title,
        'placeName': reminder.placeName,
        'triggerType': reminder.triggerType.name,
      };
      await prefs.setString(_kGeofenceCacheKey, jsonEncode(cache));
    } catch (e) {
      debugPrint('Could not cache geofence metadata: $e');
    }
  }

  Future<void> _removeCachedReminder(String reminderId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kGeofenceCacheKey);
      if (raw == null) return;
      final cache = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      cache.remove(reminderId);
      await prefs.setString(_kGeofenceCacheKey, jsonEncode(cache));
    } catch (e) {
      debugPrint('Could not remove cached geofence metadata: $e');
    }
  }

  Future<void> _clearCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kGeofenceCacheKey);
    } catch (e) {
      debugPrint('Could not clear geofence cache: $e');
    }
  }

  Future<void> registerForReminder(Reminder reminder) async {
    if (reminder.id.isEmpty || reminder.status != ReminderStatus.active) {
      return;
    }

    await _cacheReminder(reminder);

    try {
      await initialize();
      final bgStatus = await Permission.locationAlways.status;
      if (!bgStatus.isGranted) {
        return;
      }

      // Replace existing geofence for this reminder ID when updating.
      await NativeGeofenceManager.instance.removeGeofenceById(reminder.id);

      final triggerEvent = reminder.triggerType == ReminderTriggerType.arrive
          ? GeofenceEvent.enter
          : GeofenceEvent.exit;

      final geofence = Geofence(
        id: reminder.id,
        location: Location(
          latitude: reminder.latitude,
          longitude: reminder.longitude,
        ),
        radiusMeters: reminder.radius.clamp(100.0, 1000.0),
        triggers: {triggerEvent},
        iosSettings: IosGeofenceSettings(initialTrigger: false),
        androidSettings: AndroidGeofenceSettings(
          initialTriggers: const {},
          expiration: const Duration(days: 30),
          loiteringDelay: const Duration(minutes: 5),
          notificationResponsiveness: const Duration(minutes: 5),
        ),
      );

      await NativeGeofenceManager.instance.createGeofence(
        geofence,
        geofenceTriggeredCallback,
      );
    } catch (e) {
      debugPrint('Could not register geofence for ${reminder.id}: $e');
    }
  }

  Future<void> syncForReminder(Reminder reminder) async {
    if (reminder.status == ReminderStatus.active) {
      await registerForReminder(reminder);
    } else {
      await removeForReminder(reminder.id);
    }
  }

  Future<void> syncAllActive(List<Reminder> reminders) async {
    for (final reminder in reminders) {
      if (reminder.status == ReminderStatus.active) {
        await registerForReminder(reminder);
      } else {
        await removeForReminder(reminder.id);
      }
    }
  }

  Future<void> removeForReminder(String reminderId) async {
    if (reminderId.isEmpty) return;
    await _removeCachedReminder(reminderId);
    try {
      await initialize();
      await NativeGeofenceManager.instance.removeGeofenceById(reminderId);
    } catch (e) {
      debugPrint('Could not remove geofence for $reminderId: $e');
    }
  }

  Future<void> removeAll() async {
    await _clearCache();
    try {
      await initialize();
      await NativeGeofenceManager.instance.removeAllGeofences();
    } catch (e) {
      debugPrint('Could not remove all geofences: $e');
    }
  }
}
