import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/coffee_filter.dart';
import '../domain/freshness.dart';
import 'coffee_repository.dart';

/// Optional freshness reminders (local notifications, Android only).
///
/// At most two per bag, at 10:00: when it has rested and is ready to brew,
/// and when it enters its last week at its best. Everything is recomputed
/// from the library each time data or settings change.
class FreshnessNotifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static bool get supported => !kIsWeb && Platform.isAndroid;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'freshness',
      'Freshness reminders',
      channelDescription: 'When a bag is ready to brew and when to use it soon',
    ),
  );

  static Future<void> init() async {
    if (!supported || _ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _ready = true;
  }

  /// Asks for the Android 13+ notification permission. True when allowed.
  static Future<bool> requestPermission() async {
    if (!supported) return false;
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? false;
  }

  /// Never throws: a reminder problem must not break the app.
  static Future<void> reschedule(CoffeeRepository repo, {required bool enabled}) async {
    if (!supported) return;
    try {
      await _reschedule(repo, enabled: enabled);
    } catch (e) {
      debugPrint('Freshness reminders not scheduled: $e');
    }
  }

  static Future<void> _reschedule(CoffeeRepository repo, {required bool enabled}) async {
    await init();
    await _plugin.cancelAll();
    if (!enabled) return;

    final now = DateTime.now();
    for (final item in await repo.search(const CoffeeFilter())) {
      final c = item.coffee;
      final f = Freshness.of(c,
          roastDate: item.lastRoastDate,
          openedDate: item.lastOpenedDate,
          finishedDate: item.lastFinishedDate);
      if (f == null || c.id == null) continue;
      Future<void> at(int slot, DateTime day, String title, String body) async {
        final when = DateTime(day.year, day.month, day.day, 10);
        if (!when.isAfter(now)) return;
        await _plugin.zonedSchedule(
          id: c.id! * 10 + slot,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(when.toUtc(), tz.UTC),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }

      if (f.readyOn.isAfter(f.roastDate)) {
        await at(1, f.readyOn, '${c.name} is ready to brew',
            'It has rested since roasting and is entering its best days.');
      }
      await at(2, f.useSoonFrom, 'Use ${c.name} soon',
          'It has about a week left at its best.');
    }
  }
}
