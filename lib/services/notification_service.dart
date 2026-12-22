// Сервис локальных уведомлений для задач календаря.
//
// Основные части:
// - initialize настраивает плагин и часовой пояс, запрашивает разрешения.
// - scheduleTaskReminder планирует напоминание на дату задачи (в 09:00).
// - cancelTaskReminder отменяет напоминание по id задачи.
// - syncTasks пересоздаёт напоминания для списка задач.

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/task.dart';

class NotificationService {
  static const _channelId = 'task_reminders';
  static const _channelName = 'Напоминания о задачах';
  static const _channelDescription = 'Напоминания о задачах из календаря';
  // Стабильный GUID нужен плагину Windows для идентификации приложения.
  static const _windowsGuid = 'b7ce2926-f0d0-4529-b210-f7a9782f2f62';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _ready = false;
  bool _enabled = true;

  bool get isReady => _ready;
  bool get isEnabled => _enabled;

  /// Инициализирует плагин уведомлений и часовой пояс.
  Future<void> initialize({required bool enabled}) async {
    _enabled = enabled;
    if (kIsWeb) return;

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const macOs = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const windows = WindowsInitializationSettings(
      appName: 'Study Tracker',
      appUserModelId: 'com.hakurai.studytracker',
      guid: _windowsGuid,
    );

    const settings = InitializationSettings(
      android: android,
      iOS: ios,
      macOS: macOs,
      windows: windows,
    );

    try {
      await _plugin.initialize(settings: settings);
      await _configureTimeZone();
      _ready = true;

      if (_enabled) {
        await requestPermissions();
      }
    } catch (error, stackTrace) {
      // Не блокируем запуск приложения, если уведомления не поддерживаются.
      _ready = false;
      debugPrint('Notification init failed: $error');
      debugPrint('$stackTrace');
    }
  }

  Future<void> _configureTimeZone() async {
    tz_data.initializeTimeZones();
    try {
      final timeZone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
  }

  /// Запрашивает разрешение на показ уведомлений (Android 13+ / iOS).
  Future<bool> requestPermissions() async {
    if (!_ready) return false;

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    final macOs = _plugin.resolvePlatformSpecificImplementation<
        MacOSFlutterLocalNotificationsPlugin>();

    var granted = true;
    try {
      if (android != null) {
        granted = await android.requestNotificationsPermission() ?? granted;
      }
      if (ios != null) {
        granted =
            await ios.requestPermissions(alert: true, badge: true, sound: true) ??
                granted;
      }
      if (macOs != null) {
        granted =
            await macOs.requestPermissions(alert: true, badge: true, sound: true) ??
                granted;
      }
    } catch (error) {
      debugPrint('Notification permission request failed: $error');
    }
    return granted;
  }

  /// Включает или выключает напоминания.
  Future<void> setEnabled(bool value, {List<Task> tasks = const []}) async {
    _enabled = value;
    if (!_ready) return;
    if (!_enabled) {
      await _cancelAllSafe();
      return;
    }
    await requestPermissions();
    await syncTasks(tasks);
  }

  /// Планирует напоминание для задачи на 09:00 в день срока.
  Future<void> scheduleTaskReminder(Task task) async {
    if (!_ready || !_enabled || task.completed) return;
    if (!_supportsScheduling) return;

    final scheduled = tz.TZDateTime(
      tz.local,
      task.dueDate.year,
      task.dueDate.month,
      task.dueDate.day,
      9,
    );

    // Не планируем уведомление в прошлом.
    if (scheduled.isBefore(tz.TZDateTime.now(tz.local))) {
      await cancelTaskReminder(task.id);
      return;
    }

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
      iOS: const DarwinNotificationDetails(),
      macOS: const DarwinNotificationDetails(),
    );

    final body = task.notes.trim().isEmpty
        ? 'Срок выполнения задачи сегодня'
        : task.notes.trim();

    try {
      await _plugin.zonedSchedule(
        id: task.id,
        title: task.title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (error) {
      debugPrint('Notification schedule failed for task ${task.id}: $error');
    }
  }

  /// Отменяет напоминание задачи.
  Future<void> cancelTaskReminder(int taskId) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: taskId);
    } catch (error) {
      debugPrint('Notification cancel failed for task $taskId: $error');
    }
  }

  /// Синхронизирует напоминания со списком задач.
  Future<void> syncTasks(List<Task> tasks) async {
    if (!_ready || !_enabled) return;
    for (final task in tasks) {
      if (task.completed) {
        await cancelTaskReminder(task.id);
      } else {
        await scheduleTaskReminder(task);
      }
    }
  }

  Future<void> _cancelAllSafe() async {
    try {
      await _plugin.cancelAll();
    } catch (error) {
      debugPrint('Notification cancelAll failed: $error');
    }
  }

  bool get _supportsScheduling {
    if (kIsWeb) return false;
    // Windows-реализация плагина не поддерживает zonedSchedule как Android/iOS.
    if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux) {
      return false;
    }
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }
}
