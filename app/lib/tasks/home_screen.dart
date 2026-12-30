import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/feedback.dart';
import 'sidebar.dart';
import 'task.dart';
import 'task_controllers.dart';
import 'task_editor.dart';
import 'task_query.dart';
import 'task_tile.dart';
import 'week_strip.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({required this.email, super.key});

  final String email;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _wideLayout = 820.0;

  final _newTask = TextEditingController();
  final _newTaskFocus = FocusNode();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  late final AppLifecycleListener _lifecycle;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    // Pick up changes made on another device.
    _lifecycle = AppLifecycleListener(onResume: _refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _newTask.dispose();
    _newTaskFocus.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(listsProvider);
    ref.invalidate(tasksProvider);
  }

  /// New tasks land where the user is looking.
  TaskDraft _draftForView(String title) {
    final query = ref.read(queryProvider);
    return TaskDraft(
      title: title,
      listId: query.listId,
      priority: query.priority ?? TaskPriority.medium,
      dueDate:
          query.day ??
          (query.scope == TaskScope.today ? ref.read(todayProvider) : null),
    );
  }

  Future<void> _quickAdd() async {
    final title = _newTask.text.trim();
    if (title.isEmpty || _adding) return;
    _adding = true;
    final added = await tryAction(
      context,
      () => ref.read(tasksProvider.notifier).create(_draftForView(title)),
    );
    _adding = false;
    if (!mounted) return;
    if (added) _newTask.clear();
    _newTaskFocus.requestFocus();
  }

  Future<void> _addWithDetails() async {
    final draft = _draftForView(_newTask.text.trim());
    _newTask.clear();
    await showTaskEditor(context, initial: draft);
  }

  @override
  Widget build(BuildContext context) {
    // Clear the search box when another view is opened.
    ref.listen(queryProvider.select((q) => q.search), (_, search) {
      if (search != _search.text) _search.text = search;
    });
    final wide = MediaQuery.sizeOf(context).width >= _wideLayout;
    final sidebar = Sidebar(email: widget.email);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, control: true):
            _newTaskFocus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _searchFocus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.f5): _refresh,
      },
      child: Scaffold(
        drawer: wide ? null : Drawer(width: 260, child: sidebar),
        body: Row(
          children: [
            if (wide) SizedBox(width: 248, child: sidebar),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 24, 28, 0),
                    child: _content(context, wide),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, bool wide) {
    final query = ref.watch(queryProvider);
    final lists = ref.watch(listsProvider).value ?? const <TaskList>[];
    final title = switch (query.scope) {
      TaskScope.all => 'All tasks',
      TaskScope.today => 'Today',
      TaskScope.inbox => 'Inbox',
      TaskScope.list =>
        lists.where((l) => l.id == query.listId).firstOrNull?.name ?? 'List',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (!wide)
              Builder(
                builder: (context) => IconButton(
                  tooltip: 'Show lists',
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 240,
              child: TextField(
                controller: _search,
                focusNode: _searchFocus,
                onChanged: (text) => ref
                    .read(queryProvider.notifier)
                    .update((q) => q.copyWith(search: text)),
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Search (Ctrl+F)',
                  prefixIcon: Icon(Icons.search, size: 20),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Refresh (F5)',
              icon: const Icon(Icons.refresh),
              onPressed: _refresh,
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (query.scope != TaskScope.today) ...[
          const WeekStrip(),
          const SizedBox(height: 16),
        ],
        TextField(
          controller: _newTask,
          focusNode: _newTaskFocus,
          autofocus: true,
          maxLength: 200,
          onSubmitted: (_) => _quickAdd(),
          decoration: InputDecoration(
            counterText: '',
            fillColor: Theme.of(context).colorScheme.surface,
            hintText: query.day == null
                ? 'Add a task, then press Enter'
                : 'Add a task for '
                      '${describeDay(query.day!, ref.watch(todayProvider))}',
            prefixIcon: const Icon(Icons.add),
            suffixIcon: Padding(
              padding: const EdgeInsets.all(4),
              child: TextButton(
                onPressed: _addWithDetails,
                child: const Text('Add details'),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const _Filters(),
        const SizedBox(height: 4),
        Expanded(
          child: _TaskGroups(lists: lists, onRetry: _refresh),
        ),
      ],
    );
  }
}

class _Filters extends ConsumerWidget {
  const _Filters();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(queryProvider);
    final controller = ref.read(queryProvider.notifier);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final status in TaskStatus.values)
          ChoiceChip(
            label: Text(status.label),
            showCheckmark: false,
            selected: query.status == status,
            onSelected: (_) =>
                controller.update((q) => q.copyWith(status: status)),
          ),
        const SizedBox(width: 8),
        for (final priority in TaskPriority.values.reversed)
          FilterChip(
            label: Text('${priority.label} priority'),
            showCheckmark: false,
            selected: query.priority == priority,
            onSelected: (selected) => controller.update(
              (q) => q.copyWith(priority: () => selected ? priority : null),
            ),
          ),
        if (query.isFiltered)
          TextButton(
            onPressed: () => controller.open(query.scope, listId: query.listId),
            child: const Text('Clear filters'),
          ),
      ],
    );
  }
}

class _TaskGroups extends ConsumerWidget {
  const _TaskGroups({required this.lists, required this.onRetry});

  final List<TaskList> lists;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(tasksProvider);
    final query = ref.watch(queryProvider);
    final today = ref.watch(todayProvider);

    if (!state.hasValue) {
      return state.hasError && !state.isLoading
          ? _Notice('${state.error}', action: 'Try again', onPressed: onRetry)
          : const Center(child: CircularProgressIndicator());
    }

    final groups = groupTasks(state.requireValue, query, today);
    if (groups.isEmpty) {
      return query.isFiltered
          ? _Notice(
              'No tasks match these filters.',
              action: 'Clear filters',
              onPressed: () => ref
                  .read(queryProvider.notifier)
                  .open(query.scope, listId: query.listId),
            )
          : _Notice(
              query.scope == TaskScope.today
                  ? 'Nothing is due today. Tasks you add here are due today.'
                  : 'No open tasks here. Add one above to get started.',
            );
    }

    final names = {for (final list in lists) list.id: list.name};
    final rows = [
      for (final MapEntry(key: group, value: tasks) in groups.entries) ...[
        group,
        ...tasks,
      ],
    ];
    return Column(
      children: [
        if (state.hasError)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '${state.error}',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 80),
            itemCount: rows.length,
            itemBuilder: (context, i) => switch (rows[i]) {
              final Task task => TaskTile(
                key: ValueKey(task.id),
                task: task,
                listName: query.scope == TaskScope.list
                    ? null
                    : names[task.content.listId],
              ),
              final TaskGroup group => Padding(
                padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                child: Text(
                  '${group.label}  ${groups[group]!.length}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: group == TaskGroup.overdue
                        ? Theme.of(context).colorScheme.error
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              _ => null,
            },
          ),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.message, {this.action, this.onPressed});

  final String message;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        if (action != null)
          OutlinedButton(onPressed: onPressed, child: Text(action!)),
      ],
    ),
  );
}
