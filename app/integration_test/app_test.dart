// Drives the real app against the running server:
//   flutter test integration_test -d windows
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:todo_app/core/api_client.dart';
import 'package:todo_app/core/dates.dart';
import 'package:todo_app/core/session_store.dart';
import 'package:todo_app/main.dart';
import 'package:todo_app/tasks/task.dart';
import 'package:todo_app/tasks/task_controllers.dart';

const _screenshots = String.fromEnvironment('SCREENSHOTS');

/// Keeps the test away from the real saved sign-in.
class _MemoryStore implements SessionStore {
  Session? _session;

  @override
  Future<Session?> read() async => _session;
  @override
  Future<void> write(Session session) async => _session = session;
  @override
  Future<void> clear() async => _session = null;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign up, manage tasks and lists, sign out', (tester) async {
    // Type through the test's keyboard; Windows' own would interfere.
    tester.testTextInput.register();
    addTearDown(tester.testTextInput.unregister);
    final boundary = GlobalKey();

    Future<void> settle() async {
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
    }

    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        finder,
        findsWidgets,
        reason:
            'On screen: ${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList()}',
      );
      await settle();
    }

    Future<void> screenshot(String name) async {
      if (_screenshots.isEmpty) return;
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File(
        '$_screenshots/$name.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: ProviderScope(
          retry: (_, _) => null,
          overrides: [sessionStoreProvider.overrideWithValue(_MemoryStore())],
          child: const TodoApp(),
        ),
      ),
    );

    // Sign up.
    await waitFor(find.text('Sign in to To-do'));
    await tester.tap(find.text('Create an account'));
    await settle();
    final email = 'e2e-${DateTime.now().millisecondsSinceEpoch}@example.com';
    await tester.enterText(find.byType(TextFormField).first, email);
    await tester.enterText(find.byType(TextFormField).last, 'short');
    await tester.tap(find.text('Create account'));
    await settle();
    expect(find.text('Use at least 10 characters'), findsOneWidget);
    await screenshot('1-sign-up');
    await tester.enterText(
      find.byType(TextFormField).last,
      'long enough password',
    );
    await tester.tap(find.text('Create account'));
    await waitFor(
      find.text('No open tasks here. Add one above to get started.'),
    );
    await screenshot('2-empty');

    // Create a list; it opens straight away.
    await tester.tap(find.byTooltip('New list'));
    await settle();
    await tester.enterText(find.byType(TextFormField), 'Work');
    await tester.tap(find.text('Create list'));
    await waitFor(find.text('Work'));

    // Quick add into that list.
    final quickAdd = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.hintText == 'Add a task, then press Enter',
    );
    await tester.enterText(quickAdd, 'Send the invoice');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await waitFor(find.text('No date  1'));

    // More tasks, including a reminder.
    final container = ProviderScope.containerOf(tester.element(quickAdd));
    final tasks = container.read(tasksProvider.notifier);
    final list = container.read(listsProvider).requireValue.single;
    final today = container.read(todayProvider);
    Future<void> add(
      String title,
      int day,
      TaskPriority priority, {
      bool work = false,
      String? notes,
      DateTime? remindAt,
    }) => tasks.create(
      TaskDraft(
        title: title,
        notes: notes,
        priority: priority,
        listId: work ? list.id : null,
        dueDate: addDays(today, day),
        remindAt: remindAt,
      ),
    );
    await add('Renew car insurance', -2, TaskPriority.high);
    await add(
      'Prepare the client presentation',
      0,
      TaskPriority.high,
      work: true,
      notes: 'Slides, demo account, printed handouts',
      remindAt: DateTime.now().add(const Duration(hours: 3)),
    );
    await add('Buy groceries', 0, TaskPriority.low);
    await add('Book dentist appointment', 1, TaskPriority.medium);
    await add('Review the monthly budget', 1, TaskPriority.high, work: true);
    await add('Team lunch', 1, TaskPriority.low, work: true);
    await add('Water the plants', 4, TaskPriority.low);
    await add('Plan the summer trip', 20, TaskPriority.medium);
    await tester.tap(find.text('All tasks'));
    await waitFor(find.text('Overdue  1'));
    await screenshot('3-all-tasks');

    // Windows really holds the scheduled reminder.
    Future<int> scheduled() async =>
        (await FlutterLocalNotificationsPlugin().pendingNotificationRequests())
            .length;
    await tester.pump(const Duration(seconds: 2));
    expect(await scheduled(), 1);

    // Editor.
    await tester.tap(find.text('Prepare the client presentation'));
    await waitFor(find.text('Edit task'));
    await screenshot('4-editor');
    await tester.enterText(
      find.byType(TextFormField).first,
      'Prepare the demo',
    );
    await tester.tap(find.text('Save changes'));
    await waitFor(find.text('Prepare the demo'));

    // Completing it cancels its reminder.
    await tester.tap(find.bySemanticsLabel('Complete Prepare the demo').first);
    await waitFor(find.text('Completed "Prepare the demo"'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Prepare the demo'), findsNothing);
    expect(await scheduled(), 0);
    await tester.tap(find.text('Undo'));
    await waitFor(find.text('Prepare the demo'));

    // Search.
    final search = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Search (Ctrl+F)',
    );
    await tester.enterText(search, 'budget');
    await settle();
    expect(find.text('Review the monthly budget'), findsOneWidget);
    expect(find.text('Buy groceries'), findsNothing);
    await tester.tap(find.text('Clear filters'));
    await settle();
    expect(find.text('Buy groceries'), findsOneWidget);

    // Deleting the list keeps its tasks.
    await tester.tap(find.byTooltip('Options for Work'));
    await settle();
    await tester.tap(find.text('Delete list'));
    await settle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete list'));
    await settle();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byTooltip('Options for Work'), findsNothing);
    expect(container.read(tasksProvider).requireValue, hasLength(9));

    // Dark mode and a narrow window.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await settle();
    await screenshot('5-dark');
    tester.view.physicalSize =
        const Size(620, 760) * tester.view.devicePixelRatio;
    await settle();
    await screenshot('6-narrow');
    tester.view.resetPhysicalSize();
    await settle();

    await tester.tap(find.byTooltip('Sign out'));
    await waitFor(find.text('Sign in to To-do'));
    await tester.pump(const Duration(seconds: 1));
    expect(await scheduled(), 0);
  });
}
