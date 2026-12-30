import 'package:flutter/foundation.dart';

import '../core/dates.dart';
import 'task.dart';

enum TaskScope { all, today, inbox, list }

enum TaskStatus {
  open('Open'),
  done('Done'),
  any('All');

  const TaskStatus(this.label);

  final String label;
}

/// What the user has chosen to look at.
@immutable
class TaskQuery {
  const TaskQuery({
    this.scope = TaskScope.all,
    this.listId,
    this.status = TaskStatus.open,
    this.priority,
    this.day,
    this.search = '',
  });

  final TaskScope scope;
  final String? listId;
  final TaskStatus status;
  final TaskPriority? priority;
  final DateTime? day;
  final String search;

  bool get isFiltered =>
      status != TaskStatus.open ||
      priority != null ||
      day != null ||
      search.trim().isNotEmpty;

  TaskQuery copyWith({
    TaskStatus? status,
    TaskPriority? Function()? priority,
    DateTime? Function()? day,
    String? search,
  }) => TaskQuery(
    scope: scope,
    listId: listId,
    status: status ?? this.status,
    priority: priority == null ? this.priority : priority(),
    day: day == null ? this.day : day(),
    search: search ?? this.search,
  );

  bool inScope(Task task, DateTime today) => switch (scope) {
    TaskScope.all => true,
    TaskScope.today =>
      task.content.dueDate != null && !task.content.dueDate!.isAfter(today),
    TaskScope.inbox => task.content.listId == null,
    TaskScope.list => task.content.listId == listId,
  };

  bool matches(Task task, DateTime today) {
    final content = task.content;
    final text = search.trim().toLowerCase();
    return inScope(task, today) &&
        switch (status) {
          TaskStatus.open => !task.isCompleted,
          TaskStatus.done => task.isCompleted,
          TaskStatus.any => true,
        } &&
        (priority == null || content.priority == priority) &&
        (day == null || content.dueDate == day) &&
        (text.isEmpty ||
            content.title.toLowerCase().contains(text) ||
            (content.notes ?? '').toLowerCase().contains(text));
  }
}

enum TaskGroup {
  overdue('Overdue'),
  today('Today'),
  tomorrow('Tomorrow'),
  week('Next 7 days'),
  later('Later'),
  noDate('No date'),
  done('Done');

  const TaskGroup(this.label);

  final String label;

  static TaskGroup of(Task task, DateTime today) {
    if (task.isCompleted) return done;
    final due = task.content.dueDate;
    if (due == null) return noDate;
    return switch (daysBetween(today, due)) {
      < 0 => overdue,
      0 => TaskGroup.today,
      1 => tomorrow,
      < 7 => week,
      _ => later,
    };
  }
}

/// Matching tasks in the order they need attention, without empty groups.
Map<TaskGroup, List<Task>> groupTasks(
  Iterable<Task> tasks,
  TaskQuery query,
  DateTime today,
) {
  final groups = {for (final group in TaskGroup.values) group: <Task>[]};
  for (final task in tasks.where((t) => query.matches(t, today))) {
    groups[TaskGroup.of(task, today)]!.add(task);
  }
  groups.removeWhere((_, tasks) => tasks.isEmpty);
  groups.forEach((group, tasks) {
    tasks.sort(group == TaskGroup.done ? _newestDoneFirst : _mostUrgentFirst);
  });
  return groups;
}

int _newestDoneFirst(Task a, Task b) =>
    (b.completedAt ?? b.createdAt).compareTo(a.completedAt ?? a.createdAt);

int _mostUrgentFirst(Task a, Task b) {
  final (dueA, dueB) = (a.content.dueDate, b.content.dueDate);
  if (dueA != null && dueB != null && dueA != dueB) return dueA.compareTo(dueB);
  final byPriority = b.content.priority.index - a.content.priority.index;
  return byPriority != 0 ? byPriority : a.createdAt.compareTo(b.createdAt);
}
