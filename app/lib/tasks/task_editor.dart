import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/feedback.dart';
import 'task.dart';
import 'task_controllers.dart';

/// Edits [task], or creates a new one starting from [initial].
Future<void> showTaskEditor(
  BuildContext context, {
  Task? task,
  TaskDraft initial = const TaskDraft(title: ''),
}) => showDialog<void>(
  context: context,
  // A stray click outside must not throw away typing.
  barrierDismissible: false,
  builder: (_) => _TaskEditor(task: task, initial: task?.content ?? initial),
);

class _TaskEditor extends ConsumerStatefulWidget {
  const _TaskEditor({required this.task, required this.initial});

  final Task? task;
  final TaskDraft initial;

  @override
  ConsumerState<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends ConsumerState<_TaskEditor> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial.title);
  late final _notes = TextEditingController(text: widget.initial.notes);
  late var _priority = widget.initial.priority;
  late var _listId = widget.initial.listId;
  late var _dueDate = widget.initial.dueDate;
  late var _remindAt = widget.initial.remindAt;
  bool _busy = false;
  String? _reminderError;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDay(DateTime? current) {
    final today = ref.read(todayProvider);
    final initial = current ?? today;
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial.isBefore(today) ? dayOf(initial) : today,
      lastDate: DateTime(today.year + 10, 12, 31),
    );
  }

  Future<void> _pickDueDate() async {
    final day = await _pickDay(_dueDate);
    if (day != null && mounted) setState(() => _dueDate = day);
  }

  Future<void> _pickReminder() async {
    final day = await _pickDay(_remindAt ?? _dueDate);
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: _remindAt == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay.fromDateTime(_remindAt!),
      initialEntryMode: TimePickerEntryMode.input,
    );
    if (time == null || !mounted) return;
    setState(() {
      _remindAt = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      );
      _reminderError = null;
    });
  }

  Future<void> _save() async {
    final reminderChanged = _remindAt != widget.initial.remindAt;
    final reminderPassed =
        _remindAt != null && !_remindAt!.isAfter(DateTime.now());
    setState(
      () => _reminderError = reminderChanged && reminderPassed
          ? 'This time has passed. Choose a later one.'
          : null,
    );
    if (!_form.currentState!.validate() || _reminderError != null) return;

    final draft = TaskDraft(
      title: _title.text.trim(),
      notes: _notes.text.trim(),
      priority: _priority,
      listId: _listId,
      dueDate: _dueDate,
      remindAt: _remindAt,
      isCompleted: widget.initial.isCompleted,
    );
    final tasks = ref.read(tasksProvider.notifier);
    await _run(
      () => widget.task == null
          ? tasks.create(draft)
          : tasks.save(widget.task!.id, draft),
    );
  }

  Future<void> _delete() async {
    final tasks = ref.read(tasksProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await _run(() => tasks.delete(widget.task!.id));
    if (!deleted || !messenger.mounted) return;
    showMessage(
      messenger.context,
      'Deleted "${widget.task!.title}"',
      onUndo: () => tryAction(
        messenger.context,
        () => tasks.create(widget.task!.content),
      ),
    );
  }

  Future<bool> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    final worked = await tryAction(context, action);
    if (!mounted) return worked;
    if (worked) {
      Navigator.of(context).pop();
    } else {
      setState(() => _busy = false);
    }
    return worked;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = ref.watch(todayProvider);
    final lists = ref.watch(listsProvider).value ?? const <TaskList>[];
    return AlertDialog(
      title: Text(
        widget.task == null ? 'New task' : 'Edit task',
        style: theme.textTheme.titleLarge,
      ),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                const SizedBox.shrink(),
                TextFormField(
                  controller: _title,
                  autofocus: true,
                  maxLength: 200,
                  onFieldSubmitted: (_) => _busy ? null : _save(),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Enter what needs doing'
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Task',
                    counterText: '',
                  ),
                ),
                TextFormField(
                  controller: _notes,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 4000,
                  decoration: const InputDecoration(
                    labelText: 'Notes',
                    alignLabelWithHint: true,
                    counterText: '',
                  ),
                ),
                SegmentedButton<TaskPriority>(
                  segments: [
                    for (final p in TaskPriority.values)
                      ButtonSegment(
                        value: p,
                        label: Text('${p.label} priority'),
                      ),
                  ],
                  selected: {_priority},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) =>
                      setState(() => _priority = s.single),
                ),
                DropdownButtonFormField<String?>(
                  initialValue: lists.any((l) => l.id == _listId)
                      ? _listId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'List'),
                  items: [
                    const DropdownMenuItem(child: Text('Inbox')),
                    for (final list in lists)
                      DropdownMenuItem(
                        value: list.id,
                        child: Text(list.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (id) => setState(() => _listId = id),
                ),
                _DateField(
                  label: 'Due date',
                  icon: Icons.event_outlined,
                  value: _dueDate == null
                      ? null
                      : describeDay(_dueDate!, today),
                  onPick: _pickDueDate,
                  onClear: () => setState(() => _dueDate = null),
                ),
                _DateField(
                  label: 'Reminder',
                  icon: Icons.notifications_outlined,
                  value: _remindAt == null
                      ? null
                      : describeMoment(_remindAt!, today),
                  error: _reminderError,
                  onPick: _pickReminder,
                  onClear: () => setState(() {
                    _remindAt = null;
                    _reminderError = null;
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
      actionsAlignment: widget.task == null
          ? MainAxisAlignment.end
          : MainAxisAlignment.spaceBetween,
      actions: [
        if (widget.task != null)
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
            onPressed: _busy ? null : _delete,
            child: const Text('Delete task'),
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(widget.task == null ? 'Add task' : 'Save changes'),
            ),
          ],
        ),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.icon,
    required this.value,
    required this.onPick,
    required this.onClear,
    this.error,
  });

  final String label;
  final IconData icon;
  final String? value;
  final String? error;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onPick,
    child: InputDecorator(
      isEmpty: value == null,
      decoration: InputDecoration(
        labelText: label,
        errorText: error,
        prefixIcon: Icon(icon),
        suffixIcon: value == null
            ? null
            : IconButton(
                tooltip: 'Remove ${label.toLowerCase()}',
                icon: const Icon(Icons.close),
                onPressed: onClear,
              ),
      ),
      child: value == null ? null : Text(value!),
    ),
  );
}
