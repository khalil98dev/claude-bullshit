import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:todo_app/core/session_store.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('Windows keeps and forgets the sign-in', () async {
    final store = SessionStore(key: 'session-test');
    addTearDown(store.clear);
    await store.write(
      Session(
        email: 'a@example.com',
        // Real tokens are long.
        accessToken: 'a' * 2000,
        refreshToken: 'r' * 2000,
      ),
    );

    // A new store, as after restarting the app.
    final restored = await SessionStore(key: 'session-test').read();
    expect(restored?.email, 'a@example.com');
    expect(restored?.refreshToken, 'r' * 2000);

    await store.clear();
    expect(await store.read(), isNull);
  });
}
