import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth/auth_controller.dart';
import 'auth/sign_in_screen.dart';
import 'core/theme.dart';
import 'tasks/home_screen.dart';
import 'tasks/reminders.dart';

void main() {
  // Failed requests show a "Try again" button instead of retrying silently.
  runApp(ProviderScope(retry: (_, _) => null, child: const TodoApp()));
}

class TodoApp extends ConsumerWidget {
  const TodoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(reminderSyncProvider);
    final auth = ref.watch(authProvider);
    return MaterialApp(
      title: 'To-do',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      home: switch (auth) {
        AsyncData(value: final email?) => HomeScreen(email: email),
        AsyncLoading() => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
        _ => const SignInScreen(),
      },
    );
  }
}
