import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import 'task.dart';
import 'task_controllers.dart';

final remindersProvider = Provider<Reminders>(
  (ref) => WindowsReminders(FlutterLocalNotificationsPlugin()),
);

/// Keeps Windows' scheduled notifications in step with the tasks.
final reminderSyncProvider = Provider<void>((ref) {
  final reminders = ref.watch(remindersProvider);
  ref.listen(tasksProvider, fireImmediately: true, (_, tasks) {
    if (!tasks.hasValue || tasks.isLoading) return;
    reminders.sync(upcomingReminders(tasks.requireValue, DateTime.now()));
  });
});

typedef Reminder = ({String title, DateTime at});

/// Reminders still to come, by task id. Completed tasks don't remind.
Map<String, Reminder> upcomingReminders(Iterable<Task> tasks, DateTime now) => {
  for (final task in tasks)
    if (task.content.remindAt case final at?
        when !task.isCompleted && at.isAfter(now))
      task.id: (title: task.title, at: at),
};

abstract interface class Reminders {
  Future<void> sync(Map<String, Reminder> wanted);
}

/// Windows itself shows these, so they appear even while the app is closed.
class WindowsReminders implements Reminders {
  WindowsReminders(this._plugin);

  static const _settings = InitializationSettings(
    windows: WindowsInitializationSettings(
      appName: 'To-do',
      appUserModelId: 'TodoApp.Desktop',
      guid: '6f0f3c52-3d0b-4c58-9a57-0d5c1f7f2b9e',
      groupName: 'reminders',
    ),
  );

  final FlutterLocalNotificationsPlugin _plugin;
  final _scheduled = <String, ({int id, Reminder reminder})>{};
  int _nextId = 1;
  bool _ready = false;
  Future<void> _queue = Future.value();

  /// Runs one update at a time, so quick edits can't overlap.
  @override
  Future<void> sync(Map<String, Reminder> wanted) =>
      _queue = _queue.then((_) => _apply(wanted)).catchError((Object error) {
        debugPrint('Reminders could not be updated: $error');
      });

  Future<void> _apply(Map<String, Reminder> wanted) async {
    if (!_ready) {
      if (await _plugin.initialize(settings: _settings) != true) {
        throw StateError('Windows notifications are unavailable.');
      }
      // Start clean: ids from the previous run are not known any more.
      await _plugin.cancelAll();
      _ready = true;
    }

    for (final MapEntry(key: taskId, value: old)
        in _scheduled.entries.toList()) {
      if (wanted[taskId] == old.reminder) continue;
      _scheduled.remove(taskId);
      // One that has already been shown stays in the notification center.
      if (old.reminder.at.isAfter(DateTime.now())) {
        await _plugin.cancel(id: old.id);
      }
    }

    for (final MapEntry(key: taskId, value: reminder) in wanted.entries) {
      if (_scheduled.containsKey(taskId) ||
          !reminder.at.isAfter(DateTime.now())) {
        continue;
      }
      final id = _nextId++;
      await _plugin.zonedSchedule(
        id: id,
        title: reminder.title,
        body: 'Reminder from To-do',
        scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
        notificationDetails: const NotificationDetails(
          windows: WindowsNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
      _scheduled[taskId] = (id: id, reminder: reminder);
    }
  }
}
