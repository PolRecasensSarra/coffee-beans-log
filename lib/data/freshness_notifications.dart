import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/coffee_filter.dart';
import '../domain/freshness.dart';
import '../domain/models.dart';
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

    final atHome = await repo.search(const CoffeeFilter(shelf: ShelfView.atHome));
    for (final r in planReminders(atHome, DateTime.now())) {
      await _plugin.zonedSchedule(
        id: r.id,
        title: r.title,
        body: r.body,
        scheduledDate: tz.TZDateTime.from(r.when.toUtc(), tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  /// The reminders to schedule for [items] (the At home ones: open and
  /// unopened bags, a coffee possibly in both), given the current time [now].
  /// Pure, so it can be tested without the plugin.
  @visibleForTesting
  static List<PlannedReminder> planReminders(List<CoffeeListItem> items, DateTime now) {
    final out = <PlannedReminder>[];
    for (final item in items) {
      final c = item.coffee;
      if (!item.state.atHome) continue;
      final f = Freshness.of(c,
          roastDate: item.roastDate, openedDate: item.openedDate, now: now);
      if (f == null || c.id == null) continue;
      // Slots 1–2 for the open bag, 3–4 for the unopened ones.
      final base = item.state == BagState.open ? 0 : 2;
      void at(int slot, DateTime day, String title, String body) {
        final when = DateTime(day.year, day.month, day.day, 10);
        if (!when.isAfter(now)) return;
        out.add(PlannedReminder(
            id: c.id! * 10 + base + slot, when: when, title: title, body: body));
      }

      if (f.readyOn.isAfter(f.roastDate)) {
        at(1, f.readyOn, '${c.name} is ready to brew',
            'It has rested since roasting and is entering its best days.');
      }
      at(2, f.useSoonFrom, 'Use ${c.name} soon', 'It has about a week left at its best.');
    }
    return out;
  }
}

/// One local notification to schedule.
class PlannedReminder {
  const PlannedReminder(
      {required this.id, required this.when, required this.title, required this.body});
  final int id;
  final DateTime when;
  final String title;
  final String body;
}
