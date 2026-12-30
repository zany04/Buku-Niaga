import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/booking.dart';
import '../utils/formatters.dart';
import 'prefs_service.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'booking_reminders';
  static const String _channelName = 'Peringatan Tempahan';
  static const String _channelDescription =
      'Notifikasi 24 jam sebelum tempahan perlu disiapkan atau dihantar.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    for (final name in const ['Asia/Kuala_Lumpur', 'Asia/Singapore']) {
      try {
        tz.setLocalLocation(tz.getLocation(name));
        break;
      } catch (_) {
        // Skip if this timezone name isn't in the database.
      }
    }

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(settings: initSettings);
    _initialized = true;
  }


  Future<void> requestPermissions() async {
    await init();
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;

    await androidPlugin.requestNotificationsPermission();
    await androidPlugin.requestExactAlarmsPermission();
  }

  Future<void> scheduleBookingReminder(Booking booking) async {
    await init();
    final id = booking.id;
    if (id == null) return;

    await cancelBookingReminder(id);

    final enabled = await PrefsService.instance.getRemindersEnabled();
    if (!enabled || booking.status != BookingStatus.processing) return;

    final reminderTime =
        booking.dueDateTime.subtract(const Duration(hours: 24));
    if (!reminderTime.isAfter(DateTime.now())) {
      return;
    }

    final scheduledDate = tz.TZDateTime.from(reminderTime, tz.local);
    final balanceText = booking.balanceDue > 0
        ? ' • Baki: ${AppFormatters.rm(booking.balanceDue)}'
        : '';

    final body =
        '${booking.customerName} (${booking.fulfillmentType.label}) • '
        'Esok ${AppFormatters.time(booking.dueDateTime)}'
        '$balanceText';

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    try {
      await _plugin.zonedSchedule(
        id: id,
        title: 'Peringatan Tempahan Esok',
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } on PlatformException catch (e) {
      debugPrint('Exact alarm unavailable (${e.code}), using inexact alarm.');
      await _plugin.zonedSchedule(
        id: id,
        title: 'Peringatan Tempahan Esok',
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> cancelBookingReminder(int bookingId) async {
    await init();
    await _plugin.cancel(id: bookingId);
  }

  Future<void> cancelAllReminders() async {
    await init();
    await _plugin.cancelAll();
  }

  Future<void> rescheduleAllActive(List<Booking> activeBookings) async {
    await init();
    await _plugin.cancelAll();

    final enabled = await PrefsService.instance.getRemindersEnabled();
    if (!enabled) return;

    for (final booking in activeBookings) {
      if (booking.status == BookingStatus.processing) {
        await scheduleBookingReminder(booking);
      }
    }
  }
}
