import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart' hide Person;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/festivals.dart';
import '../models/person.dart';

/// Reminders live on the phone. No server needed.
/// Each time the app opens, it plans the next 14 days:
///   morning: who to ping today, plus birthdays and festivals
///   evening: "who did you meet today?" so you log it by voice
class Reminders {
  Reminders._();
  static final instance = Reminders._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _kMorningH = 'morning_h', _kMorningM = 'morning_m';
  static const _kEveningH = 'evening_h', _kEveningM = 'evening_m';
  static const _kOn = 'reminders_on';
  static const _kWeekly = 'log_weekly';

  int morningH = 9, morningM = 0, eveningH = 21, eveningM = 30;
  bool on = true;

  /// false: ask every evening who you met. true: ask once, Sunday evening, for the whole week.
  bool weekly = false;

  /// Which tab to open after a notification tap. 1 = Today, 2 = Talk.
  static final openTab = ValueNotifier<int?>(null);

  static void _onTap(NotificationResponse r) {
    final p = r.payload;
    if (p == 'talk') openTab.value = 2;
    if (p == 'today') openTab.value = 1;
  }

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    final prefs = await SharedPreferences.getInstance();
    morningH = prefs.getInt(_kMorningH) ?? 9;
    morningM = prefs.getInt(_kMorningM) ?? 0;
    eveningH = prefs.getInt(_kEveningH) ?? 21;
    eveningM = prefs.getInt(_kEveningM) ?? 30;
    on = prefs.getBool(_kOn) ?? true;
    weekly = prefs.getBool(_kWeekly) ?? false;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: _onTap,
      );
      _ready = true;
      // App opened by tapping a notification while it was closed.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final r = launch?.notificationResponse;
      if ((launch?.didNotificationLaunchApp ?? false) && r != null) _onTap(r);
    } catch (_) {
      _ready = false;
    }
  }

  Future<bool> askPermission() async {
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final a = await ios?.requestPermissions(alert: true, badge: true, sound: true);
    final b = await android?.requestNotificationsPermission();
    return (a ?? true) && (b ?? true);
  }

  Future<void> saveTimes({int? mh, int? mm, int? eh, int? em, bool? enabled, bool? weeklyLog}) async {
    final prefs = await SharedPreferences.getInstance();
    if (mh != null) await prefs.setInt(_kMorningH, morningH = mh);
    if (mm != null) await prefs.setInt(_kMorningM, morningM = mm);
    if (eh != null) await prefs.setInt(_kEveningH, eveningH = eh);
    if (em != null) await prefs.setInt(_kEveningM, eveningM = em);
    if (enabled != null) await prefs.setBool(_kOn, on = enabled);
    if (weeklyLog != null) await prefs.setBool(_kWeekly, weekly = weeklyLog);
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'butterflies_daily',
      'Daily pings',
      channelDescription: 'Who to reach out to today, and your evening log.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> reschedule(List<Person> people) async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      if (!on) return;
      final now = DateTime.now();
      for (var i = 0; i < 14; i++) {
        final day = DateTime(now.year, now.month, now.day).add(Duration(days: i));

        // Morning: who is due that day, plus occasions.
        final morning = DateTime(day.year, day.month, day.day, morningH, morningM);
        if (morning.isAfter(now)) {
          final body = _morningText(people, day);
          if (body != null) {
            await _schedule(id: 100 + i, at: morning, title: 'Ping these today', body: body, payload: 'today');
          }
        }

        // Evening: record the good souls you met. Daily, or once a week on Sunday.
        // Sundays also carry the weekly review (Never Eat Alone, ch. 20).
        final evening = DateTime(day.year, day.month, day.day, eveningH, eveningM);
        final sunday = day.weekday == DateTime.sunday;
        if (evening.isAfter(now) && (!weekly || sunday)) {
          await _schedule(
            id: 200 + i,
            at: evening,
            title: weekly
                ? 'Good souls you met this week?'
                : (sunday ? 'Good souls today? Then your Sunday review' : 'Met a good soul today?'),
            body: weekly
                ? 'Tap and talk for two minutes about everyone you met. Butterflies sorts it and tells you who to ping.'
                : 'Tap and record them. Butterflies sorts it and reminds you to ping them.',
            payload: 'talk',
          );
        }
      }
    } catch (_) {
      // Reminders are best effort. The app works without them.
    }
  }

  Future<void> _schedule({required int id, required DateTime at, required String title, required String body, String? payload}) {
    // Converting the local time to a UTC instant means we never need the
    // phone's time zone name. The notification fires at that local time.
    return _plugin.zonedSchedule(
      id: id,
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
      payload: payload,
    );
  }

  String? _morningText(List<Person> people, DateTime day) {
    final occ = upcomingOccasions(people, from: day, days: 1);
    final due = people.where((p) {
      final c = p.cadence;
      if (p.lost || c == null) return false; // inner circle: no reminders
      if (p.snoozeUntil != null && p.snoozeUntil!.isAfter(day)) return false;
      if (p.lastContact == null) return true;
      return day.difference(p.lastContact!).inDays >= c;
    }).toList()
      ..sort((a, b) => b.urgency.compareTo(a.urgency));

    final parts = <String>[];
    // Follow up within a day of meeting (Never Eat Alone, ch. 13). Only on the first morning.
    final today = DateTime.now();
    if (day.difference(DateTime(today.year, today.month, today.day)).inDays <= 1) {
      final fresh = people.where((p) => p.needsFollowUp).map((p) => p.firstName).take(3).toList();
      if (fresh.isNotEmpty) parts.add('Thank ${fresh.join(', ')} for yesterday');
    }
    for (final o in occ.take(3)) {
      parts.add(o.isBirthday ? "${o.person.firstName}'s birthday" : '${o.label} for ${o.person.firstName}');
    }
    if (due.isNotEmpty) {
      final names = due.take(3).map((p) => p.firstName).join(', ');
      parts.add(due.length > 3 ? 'Ping $names and ${due.length - 3} more' : 'Ping $names');
    }
    if (parts.isEmpty) return null;
    return parts.join('. ');
  }

  Future<void> testNow() async {
    if (!_ready) return;
    await _plugin.show(
      id: 1,
      title: 'Butterflies',
      body: 'Met a good soul today? Tap to record them.',
      notificationDetails: _details,
      payload: 'talk',
    );
  }
}
