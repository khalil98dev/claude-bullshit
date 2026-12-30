import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';

/// The signed-in user's email, or null when nobody is signed in.
final authProvider = AsyncNotifierProvider<AuthController, String?>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<String?> {
  ApiClient get _api => ref.read(apiClientProvider);

  @override
  Future<String?> build() async {
    _api.onSessionExpired = () => state = const AsyncData(null);
    return (await _api.restore())?.email;
  }

  Future<void> signIn(String email, String password) async {
    final session = await _api.signIn(email, password);
    state = AsyncData(session.email);
  }

  Future<void> createAccount(String email, String password) async {
    await _api.register(email, password);
    await signIn(email, password);
  }

  Future<void> signOut() async {
    await _api.signOut();
    state = const AsyncData(null);
  }
}
