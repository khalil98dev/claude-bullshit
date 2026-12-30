import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../core/api_client.dart';
import 'task.dart';
import 'task_query.dart';

final tasksProvider = AsyncNotifierProvider<TasksController, List<Task>>(
  TasksController.new,
);
final listsProvider = AsyncNotifierProvider<ListsController, List<TaskList>>(
  ListsController.new,
);
final queryProvider = NotifierProvider<QueryController, TaskQuery>(
  QueryController.new,
);

Future<List<T>> _fetchAll<T>(
  Ref ref,
  String path,
  T Function(Map<String, dynamic>) parse,
) async {
  // Reload for whoever signs in next.
  if (await ref.watch(authProvider.future) == null) return [];
  final rows = await ref
      .read(apiClientProvider)
      .send<List<dynamic>>('GET', path);
  return [for (final row in rows) parse(row as Map<String, dynamic>)];
}

class TasksController extends AsyncNotifier<List<Task>> {
  ApiClient get _api => ref.read(apiClientProvider);
  List<Task> get _tasks => state.value ?? const [];

  @override
  Future<List<Task>> build() => _fetchAll(ref, '/api/tasks', Task.fromJson);

  Future<void> create(TaskDraft draft) async {
    final json = await _api.send<Map<String, dynamic>>(
      'POST',
      '/api/tasks',
      body: draft.toJson(),
    );
    state = AsyncData([..._tasks, Task.fromJson(json)]);
  }

  Future<void> save(String id, TaskDraft draft) async {
    final json = await _api.send<Map<String, dynamic>>(
      'PUT',
      '/api/tasks/$id',
      body: draft.toJson(),
    );
    final saved = Task.fromJson(json);
    state = AsyncData([for (final t in _tasks) t.id == id ? saved : t]);
  }

  Future<void> delete(String id) async {
    await _api.send<void>('DELETE', '/api/tasks/$id');
    state = AsyncData([
      for (final t in _tasks)
        if (t.id != id) t,
    ]);
  }
}

class ListsController extends AsyncNotifier<List<TaskList>> {
  ApiClient get _api => ref.read(apiClientProvider);
  List<TaskList> get _lists => state.value ?? const [];

  @override
  Future<List<TaskList>> build() =>
      _fetchAll(ref, '/api/lists', TaskList.fromJson);

  Future<TaskList> create(String name) async {
    final json = await _api.send<Map<String, dynamic>>(
      'POST',
      '/api/lists',
      body: {'name': name},
    );
    final list = TaskList.fromJson(json);
    state = AsyncData([..._lists, list]);
    return list;
  }

  Future<void> rename(String id, String name) async {
    final json = await _api.send<Map<String, dynamic>>(
      'PUT',
      '/api/lists/$id',
      body: {'name': name},
    );
    final saved = TaskList.fromJson(json);
    state = AsyncData([for (final l in _lists) l.id == id ? saved : l]);
  }

  Future<void> delete(String id) async {
    await _api.send<void>('DELETE', '/api/lists/$id');
    if (ref.read(queryProvider).listId == id) {
      ref.read(queryProvider.notifier).open(TaskScope.all);
    }
    state = AsyncData([
      for (final l in _lists)
        if (l.id != id) l,
    ]);
    // The server moved the list's tasks to the inbox.
    ref.invalidate(tasksProvider);
  }
}

class QueryController extends Notifier<TaskQuery> {
  @override
  TaskQuery build() {
    // Start fresh when a different person signs in.
    ref.watch(authProvider.select((auth) => auth.value));
    return const TaskQuery();
  }

  void open(TaskScope scope, {String? listId}) =>
      state = TaskQuery(scope: scope, listId: listId);

  void update(TaskQuery Function(TaskQuery) change) => state = change(state);
}
