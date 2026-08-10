import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _supported = false;

  Future<void> init() async {
    _supported = Platform.isAndroid || Platform.isIOS;
    if (!_supported) return;
    try {
      tzdata.initializeTimeZones();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      await _plugin.initialize(
        const InitializationSettings(android: android, iOS: ios),
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  bool get available => _ready;

  static tz.TZDateTime _instant(DateTime local) {
    return tz.TZDateTime.from(local.toUtc(), tz.UTC);
  }

  Future<void> _requestPermission() async {
    if (!_supported || !_ready) return;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestNotificationsPermission();
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      await ios?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (_) {}
  }

  Future<void> schedulePlanReminder({
    required String planId,
    required String title,
    required DateTime startDate,
    required String location,
  }) async {
    if (!_supported || !_ready) return;
    await _requestPermission();
    try {
      final id = planId.hashCode & 0x7fffffff;
      final at = DateTime(startDate.year, startDate.month, startDate.day, 8, 0);
      if (!at.isAfter(DateTime.now())) return;
      await _plugin.zonedSchedule(
        id,
        '$title is coming up \u2764',
        location.isEmpty
            ? 'Get ready for $title'
            : 'Get ready for $title \u2014 $location',
        _instant(at),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'plan_reminders',
            'Plan reminders',
            channelDescription: 'Reminders for upcoming plans',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {}
  }

  Future<void> cancelPlanReminder(String planId) async {
    if (!_supported || !_ready) return;
    try {
      await _plugin.cancel(planId.hashCode & 0x7fffffff);
    } catch (_) {}
  }

  Future<void> showNow({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_supported || !_ready) return;
    await _requestPermission();
    try {
      await _plugin.show(
        id,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'our_plans_quick',
            'Our Plans',
            channelDescription: 'Our Plans notifications',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (_) {}
  }
}
