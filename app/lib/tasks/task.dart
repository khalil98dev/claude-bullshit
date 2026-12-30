import 'package:intl/intl.dart';

enum TaskPriority {
  low('Low'),
  medium('Medium'),
  high('High');

  const TaskPriority(this.label);

  /// Shown to the user, and the value the server expects.
  final String label;

  static TaskPriority parse(String value) =>
      values.firstWhere((p) => p.label == value);
}

class TaskList {
  const TaskList({required this.id, required this.name});

  factory TaskList.fromJson(Map<String, dynamic> json) =>
      TaskList(id: json['id'] as String, name: json['name'] as String);

  final String id;
  final String name;
}

/// The parts of a task that the user can edit.
class TaskDraft {
  const TaskDraft({
    required this.title,
    this.notes,
    this.priority = TaskPriority.medium,
    this.listId,
    this.dueDate,
    this.remindAt,
    this.isCompleted = false,
  });

  final String title;
  final String? notes;
  final TaskPriority priority;
  final String? listId;
  final DateTime? dueDate;
  final DateTime? remindAt;
  final bool isCompleted;

  TaskDraft withCompleted(bool isCompleted) => TaskDraft(
    title: title,
    notes: notes,
    priority: priority,
    listId: listId,
    dueDate: dueDate,
    remindAt: remindAt,
    isCompleted: isCompleted,
  );

  Map<String, dynamic> toJson() => {
    'title': title,
    'notes': notes,
    'priority': priority.label,
    'listId': listId,
    'dueDate': dueDate == null
        ? null
        : DateFormat('yyyy-MM-dd', 'en_US').format(dueDate!),
    'remindAt': remindAt?.toUtc().toIso8601String(),
    'isCompleted': isCompleted,
  };
}

class Task {
  const Task({
    required this.id,
    required this.content,
    required this.createdAt,
    this.completedAt,
  });

  factory Task.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) => switch (json[key]) {
      final String value => DateTime.parse(value).toLocal(),
      _ => null,
    };
    return Task(
      id: json['id'] as String,
      createdAt: date('createdAt')!,
      completedAt: date('completedAt'),
      content: TaskDraft(
        title: json['title'] as String,
        notes: json['notes'] as String?,
        priority: TaskPriority.parse(json['priority'] as String),
        listId: json['listId'] as String?,
        dueDate: date('dueDate'),
        remindAt: date('remindAt'),
        isCompleted: json['completedAt'] != null,
      ),
    );
  }

  final String id;
  final TaskDraft content;
  final DateTime createdAt;
  final DateTime? completedAt;

  String get title => content.title;
  bool get isCompleted => content.isCompleted;
}
