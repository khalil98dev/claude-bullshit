import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../core/dates.dart';
import '../core/feedback.dart';
import 'task.dart';
import 'task_controllers.dart';
import 'task_query.dart';

class Sidebar extends ConsumerWidget {
  const Sidebar({required this.email, super.key});

  final String email;

  Future<void> _createList(BuildContext context, WidgetRef ref) async {
    final name = await _askListName(
      context,
      title: 'New list',
      action: 'Create list',
    );
    if (name == null || !context.mounted) return;
    await tryAction(context, () async {
      final list = await ref.read(listsProvider.notifier).create(name);
      ref.read(queryProvider.notifier).open(TaskScope.list, listId: list.id);
    });
  }

  Future<void> _renameList(
    BuildContext context,
    WidgetRef ref,
    TaskList list,
  ) async {
    final name = await _askListName(
      context,
      title: 'Rename list',
      action: 'Rename',
      initial: list.name,
    );
    if (name == null || !context.mounted) return;
    await tryAction(
      context,
      () => ref.read(listsProvider.notifier).rename(list.id, name),
    );
  }

  Future<void> _deleteList(
    BuildContext context,
    WidgetRef ref,
    TaskList list,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Delete "${list.name}"?',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        content: const Text('Its tasks are kept and move to your inbox.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete list'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await tryAction(
      context,
      () => ref.read(listsProvider.notifier).delete(list.id),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final query = ref.watch(queryProvider);
    final today = ref.watch(todayProvider);
    final tasks = ref.watch(tasksProvider).value ?? const <Task>[];
    final lists = ref.watch(listsProvider).value ?? const <TaskList>[];

    Widget item(
      IconData icon,
      String label,
      TaskScope scope, {
      String? listId,
      Widget? menu,
    }) {
      final target = TaskQuery(scope: scope, listId: listId);
      final selected = query.scope == scope && query.listId == listId;
      final count = tasks.where((t) => target.matches(t, today)).length;
      return ListTile(
        dense: true,
        selected: selected,
        selectedTileColor: colors.primaryContainer,
        selectedColor: colors.onPrimaryContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding: EdgeInsets.only(left: 12, right: menu == null ? 14 : 0),
        horizontalTitleGap: 10,
        leading: Icon(icon, size: 20),
        title: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (count > 0) Text('$count', style: const TextStyle(fontSize: 13)),
            ?menu,
          ],
        ),
        onTap: () {
          ref.read(queryProvider.notifier).open(scope, listId: listId);
          Scaffold.of(context).closeDrawer();
        },
      );
    }

    return Material(
      color: colors.surfaceContainer,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  item(Icons.checklist, 'All tasks', TaskScope.all),
                  item(Icons.today_outlined, 'Today', TaskScope.today),
                  item(Icons.inbox_outlined, 'Inbox', TaskScope.inbox),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 20, 0, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Lists',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: 'New list',
                          icon: const Icon(Icons.add, size: 20),
                          onPressed: () => _createList(context, ref),
                        ),
                      ],
                    ),
                  ),
                  if (lists.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'Group tasks with lists, like Work or Shopping.',
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  for (final list in lists)
                    item(
                      Icons.folder_outlined,
                      list.name,
                      TaskScope.list,
                      listId: list.id,
                      menu: PopupMenuButton<void>(
                        tooltip: 'Options for ${list.name}',
                        iconSize: 18,
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            onTap: () => _renameList(context, ref, list),
                            child: const Text('Rename list'),
                          ),
                          PopupMenuItem(
                            onTap: () => _deleteList(context, ref, list),
                            child: const Text('Delete list'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Divider(height: 1, color: colors.outlineVariant),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sign out',
                    icon: const Icon(Icons.logout, size: 20),
                    onPressed: () => ref.read(authProvider.notifier).signOut(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<String?> _askListName(
  BuildContext context, {
  required String title,
  required String action,
  String initial = '',
}) => showDialog<String>(
  context: context,
  builder: (_) =>
      _ListNameDialog(title: title, action: action, initial: initial),
);

class _ListNameDialog extends StatefulWidget {
  const _ListNameDialog({
    required this.title,
    required this.action,
    required this.initial,
  });

  final String title;
  final String action;
  final String initial;

  @override
  State<_ListNameDialog> createState() => _ListNameDialogState();
}

class _ListNameDialogState extends State<_ListNameDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.pop(context, _name.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
    content: SizedBox(
      width: 340,
      child: Form(
        key: _form,
        child: TextFormField(
          controller: _name,
          autofocus: true,
          maxLength: 60,
          onFieldSubmitted: (_) => _submit(),
          validator: (value) =>
              (value ?? '').trim().isEmpty ? 'Enter a name for the list' : null,
          decoration: const InputDecoration(labelText: 'List name'),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: Text(widget.action)),
    ],
  );
}
