import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/feedback.dart';
import 'priority_style.dart';
import 'task.dart';
import 'task_controllers.dart';
import 'task_editor.dart';

class TaskTile extends ConsumerWidget {
  const TaskTile({required this.task, this.listName, super.key});

  final Task task;

  /// Shown when tasks from several lists are mixed.
  final String? listName;

  Future<void> _setCompleted(
    BuildContext context,
    WidgetRef ref,
    bool completed,
  ) async {
    final tasks = ref.read(tasksProvider.notifier);
    final saved = await tryAction(
      context,
      () => tasks.save(task.id, task.content.withCompleted(completed)),
    );
    if (!saved || !completed || !context.mounted) return;
    final messengerContext = ScaffoldMessenger.of(context).context;
    showMessage(
      context,
      'Completed "${task.title}"',
      onUndo: () => tryAction(
        messengerContext,
        () => tasks.save(task.id, task.content.withCompleted(false)),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final today = ref.watch(todayProvider);
    final content = task.content;
    final due = content.dueDate;
    final overdue = due != null && !task.isCompleted && due.isBefore(today);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showTaskEditor(context, task: task),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
            child: Row(
              children: [
                Checkbox(
                  value: task.isCompleted,
                  semanticLabel: 'Complete ${task.title}',
                  shape: const CircleBorder(),
                  side: BorderSide(
                    color: content.priority.color(colors),
                    width: 2,
                  ),
                  onChanged: (value) => _setCompleted(context, ref, value!),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        content.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          color: task.isCompleted
                              ? colors.onSurfaceVariant
                              : colors.onSurface,
                          decoration: task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      if (content.notes case final notes?)
                        Text(
                          notes.replaceAll('\n', ' '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Flexible(
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    runSpacing: 2,
                    children: [
                      if (content.priority == TaskPriority.high &&
                          !task.isCompleted)
                        _Detail(Icons.flag, 'High', color: colors.error),
                      if (listName != null)
                        _Detail(Icons.folder_outlined, listName!),
                      if (content.remindAt case final at?
                          when !task.isCompleted && at.isAfter(DateTime.now()))
                        _Detail(
                          Icons.notifications_outlined,
                          describeMoment(at, today),
                        ),
                      if (due != null)
                        _Detail(
                          Icons.event_outlined,
                          describeDay(due, today),
                          color: overdue ? colors.error : null,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.icon, this.text, {this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(left: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Icon(icon, size: 16, color: color),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
