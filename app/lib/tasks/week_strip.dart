import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import 'priority_style.dart';
import 'task.dart';
import 'task_controllers.dart';

/// The coming seven days. Each open task is one mark, coloured by priority,
/// so a heavy day is visible at a glance. Pressing a day shows only that day.
class WeekStrip extends ConsumerWidget {
  const WeekStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final query = ref.watch(queryProvider);
    final open = (ref.watch(tasksProvider).value ?? const <Task>[]).where(
      (t) => !t.isCompleted && query.inScope(t, today),
    );
    return Row(
      spacing: 8,
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: _Day(
              day: addDays(today, i),
              isToday: i == 0,
              selected: query.day == addDays(today, i),
              tasks:
                  [
                    for (final t in open)
                      if (t.content.dueDate == addDays(today, i)) t,
                  ]..sort(
                    (a, b) =>
                        b.content.priority.index - a.content.priority.index,
                  ),
              onPressed: (day) => ref
                  .read(queryProvider.notifier)
                  .update(
                    (q) => q.copyWith(day: () => q.day == day ? null : day),
                  ),
            ),
          ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.isToday,
    required this.selected,
    required this.tasks,
    required this.onPressed,
  });

  static const _maxMarks = 6;

  final DateTime day;
  final bool isToday;
  final bool selected;
  final List<Task> tasks;
  final ValueChanged<DateTime> onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = selected ? colors.onPrimary : colors.onSurface;
    final count = tasks.length;
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${DateFormat.MMMMEEEEd().format(day)}, '
          '$count ${count == 1 ? 'task' : 'tasks'}',
      excludeSemantics: true,
      child: Material(
        color: selected ? colors.primary : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: selected || isToday ? colors.primary : colors.outlineVariant,
            width: isToday ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onPressed(day),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isToday ? 'Today' : DateFormat.E().format(day),
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 13,
                    color: selected ? foreground : colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  '${day.day}',
                  style: TextStyle(
                    fontFamily: displayFont,
                    fontSize: 28,
                    height: 1.25,
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final task in tasks.take(_maxMarks))
                      Flexible(
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 5),
                          height: 14,
                          margin: const EdgeInsets.only(right: 3),
                          decoration: BoxDecoration(
                            color: selected
                                ? foreground
                                : task.content.priority.color(colors),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    if (count > _maxMarks)
                      Text(
                        '+${count - _maxMarks}',
                        style: TextStyle(
                          fontSize: 12,
                          height: 14 / 12,
                          color: foreground,
                        ),
                      )
                    else
                      const SizedBox(height: 14),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
