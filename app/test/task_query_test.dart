import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/dates.dart';
import 'package:todo_app/tasks/reminders.dart';
import 'package:todo_app/tasks/task.dart';
import 'package:todo_app/tasks/task_query.dart';

final today = DateTime(2026, 12, 30);

Task task(
  String title, {
  int? due,
  TaskPriority priority = TaskPriority.medium,
  String? listId,
  String? notes,
  DateTime? remindAt,
  bool done = false,
}) => Task(
  id: title,
  createdAt: today,
  completedAt: done ? today : null,
  content: TaskDraft(
    title: title,
    notes: notes,
    priority: priority,
    listId: listId,
    dueDate: due == null ? null : addDays(today, due),
    remindAt: remindAt,
    isCompleted: done,
  ),
);

Map<String, List<String>> titles(List<Task> tasks, TaskQuery query) => {
  for (final MapEntry(:key, :value) in groupTasks(tasks, query, today).entries)
    key.label: [for (final t in value) t.title],
};

void main() {
  test('groups open tasks by when they are due, most urgent first', () {
    final tasks = [
      task('someday'),
      task('later', due: 7),
      task('week', due: 6),
      task('tomorrow', due: 1),
      task('today low', due: 0, priority: TaskPriority.low),
      task('today high', due: 0, priority: TaskPriority.high),
      task('late', due: -1),
      task('finished', due: -1, done: true),
    ];
    expect(titles(tasks, const TaskQuery()), {
      'Overdue': ['late'],
      'Today': ['today high', 'today low'],
      'Tomorrow': ['tomorrow'],
      'Next 7 days': ['week'],
      'Later': ['later'],
      'No date': ['someday'],
    });
    expect(titles(tasks, const TaskQuery(status: TaskStatus.done)), {
      'Done': ['finished'],
    });
  });

  test('filters by view, text, priority and day', () {
    final tasks = [
      task('Buy milk', due: 0, listId: 'home', priority: TaskPriority.high),
      task('Call bank', due: -2, notes: 'ask about MILK money'),
      task('Plan trip', due: 3),
    ];
    Set<String> found(TaskQuery query) =>
        titles(tasks, query).values.expand((t) => t).toSet();

    expect(found(const TaskQuery(scope: TaskScope.today)), {
      'Buy milk',
      'Call bank',
    });
    expect(found(const TaskQuery(scope: TaskScope.inbox)), {
      'Call bank',
      'Plan trip',
    });
    expect(found(const TaskQuery(scope: TaskScope.list, listId: 'home')), {
      'Buy milk',
    });
    expect(found(const TaskQuery(search: ' milk ')), {'Buy milk', 'Call bank'});
    expect(found(const TaskQuery(priority: TaskPriority.high)), {'Buy milk'});
    expect(found(TaskQuery(day: addDays(today, 3))), {'Plan trip'});
  });

  test('reminds only about open tasks with a future reminder', () {
    final now = DateTime(2026, 12, 30, 12);
    final soon = now.add(const Duration(minutes: 5));
    final tasks = [
      task('soon', remindAt: soon),
      task('past', remindAt: now.subtract(const Duration(minutes: 5))),
      task('done', remindAt: soon, done: true),
      task('none'),
    ];
    expect(upcomingReminders(tasks, now), {'soon': (title: 'soon', at: soon)});
  });

  test('sends a due date as a plain day and a reminder in UTC', () {
    final json = TaskDraft(
      title: 'x',
      dueDate: DateTime(2027, 1, 5),
      remindAt: DateTime.utc(2027, 1, 5, 6).toLocal(),
    ).toJson();
    expect(json['dueDate'], '2027-01-05');
    expect(json['remindAt'], '2027-01-05T06:00:00.000Z');
  });
}
