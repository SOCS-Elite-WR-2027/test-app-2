import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/reminder.dart';
import '../screens/home_screen.dart';
import '../services/geofence_service.dart';
import '../services/reminder_service.dart';

const String kNotificationActionDone = 'action_done';
const String kNotificationActionSnooze = 'action_snooze';

@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  await NotificationService.instance.handleNotificationResponse(
    response,
    isBackground: true,
  );
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static const String _channelId = 'location_reminders_channel';
  static const String _channelName = 'Location Reminders';
  static const String _channelDescription =
      'Notifications triggered when you arrive at or leave a reminder place.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    tz.initializeTimeZones();

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidSettings);

    try {
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          handleNotificationResponse(response, isBackground: false);
        },
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      );
      _initialized = true;
    } catch (e) {
      debugPrint('Notification initialization failed: $e');
    }
  }

  NotificationDetails _reminderDetails() {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction(
          kNotificationActionDone,
          'Done',
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          kNotificationActionSnooze,
          'Snooze (10m)',
          cancelNotification: true,
        ),
      ],
    );
    return const NotificationDetails(android: androidDetails);
  }

  Future<void> showReminderNotification({
    required String reminderId,
    required String userId,
    required String title,
    required String body,
  }) async {
    await initialize();
    final payload = jsonEncode({
      'reminderId': reminderId,
      'userId': userId,
      'title': title,
      'body': body,
    });

    try {
      await _plugin.show(
        id: reminderId.hashCode & 0x7fffffff,
        title: title,
        body: body,
        notificationDetails: _reminderDetails(),
        payload: payload,
      );
    } catch (e) {
      debugPrint('Failed to show notification: $e');
    }
  }

  Future<void> snoozeReminder({
    required String reminderId,
    required String userId,
    required String title,
    required String body,
    Duration delay = const Duration(minutes: 10),
  }) async {
    await initialize();
    final scheduledDate = tz.TZDateTime.now(tz.local).add(delay);
    final payload = jsonEncode({
      'reminderId': reminderId,
      'userId': userId,
      'title': title,
      'body': body,
    });

    try {
      await _plugin.zonedSchedule(
        id: (reminderId.hashCode + 1) & 0x7fffffff,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: _reminderDetails(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Failed to snooze notification: $e');
    }
  }

  Future<void> handleNotificationResponse(
    NotificationResponse response, {
    required bool isBackground,
  }) async {
    final rawPayload = response.payload;
    if (rawPayload == null || rawPayload.isEmpty) return;

    Map<String, dynamic> data;
    try {
      data = jsonDecode(rawPayload) as Map<String, dynamic>;
    } catch (_) {
      return;
    }

    final reminderId = data['reminderId'] as String? ?? '';
    final userId = data['userId'] as String? ?? '';
    final title = data['title'] as String? ?? 'RemindMeThere';
    final body = data['body'] as String? ?? 'You have a location reminder.';

    if (response.actionId == kNotificationActionDone) {
      await GeofenceService.instance.removeForReminder(reminderId);
      try {
        await ReminderService().updateStatus(
          userId: userId,
          reminderId: reminderId,
          status: ReminderStatus.completed,
        );
      } catch (e) {
        debugPrint('Could not mark reminder done in Firestore: $e');
      }
      return;
    }

    if (response.actionId == kNotificationActionSnooze) {
      await snoozeReminder(
        reminderId: reminderId,
        userId: userId,
        title: title,
        body: body,
      );
      return;
    }

    // Body tapped in foreground: open the user's reminders screen.
    if (!isBackground && userId.isNotEmpty) {
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => HomeScreen(userId: userId),
        ),
      );
    }
  }
}
