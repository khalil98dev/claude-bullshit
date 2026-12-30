import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/api_client.dart';
import 'package:todo_app/core/session_store.dart';

class FakeStore implements SessionStore {
  Session? session = const Session(
    email: 'a@example.com',
    accessToken: 'expired',
    refreshToken: 'refresh',
  );

  @override
  Future<Session?> read() async => session;
  @override
  Future<void> write(Session value) async => session = value;
  @override
  Future<void> clear() async => session = null;
}

/// Accepts only the token "fresh".
class FakeServer implements HttpClientAdapter {
  FakeServer({this.refreshStatus = 200});

  final int refreshStatus;
  int refreshes = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path == '/api/auth/refresh') {
      refreshes++;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return _json(refreshStatus, {
        'accessToken': 'fresh',
        'refreshToken': 'refresh2',
      });
    }
    final ok = options.headers['Authorization'] == 'Bearer fresh';
    return _json(ok ? 200 : 401, <Object>[]);
  }

  ResponseBody _json(int status, Object body) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

void main() {
  test('renews an expired sign-in once for simultaneous requests', () async {
    final server = FakeServer();
    final store = FakeStore();
    final api = ApiClient(Dio()..httpClientAdapter = server, store);
    await api.restore();

    await Future.wait([
      api.send<List<dynamic>>('GET', '/api/tasks'),
      api.send<List<dynamic>>('GET', '/api/lists'),
    ]);

    expect(server.refreshes, 1);
    expect(store.session!.accessToken, 'fresh');
    expect(store.session!.email, 'a@example.com');
  });

  test('signs out when the sign-in can no longer be renewed', () async {
    final store = FakeStore();
    final api = ApiClient(
      Dio()..httpClientAdapter = FakeServer(refreshStatus: 401),
      store,
    );
    var expired = false;
    api.onSessionExpired = () => expired = true;
    await api.restore();

    await expectLater(
      api.send<List<dynamic>>('GET', '/api/tasks'),
      throwsA(isA<ApiException>()),
    );
    expect(expired, isTrue);
    expect(store.session, isNull);
  });

  test('stays signed in when the server has a temporary problem', () async {
    final store = FakeStore();
    final api = ApiClient(
      Dio()..httpClientAdapter = FakeServer(refreshStatus: 503),
      store,
    );
    await api.restore();

    await expectLater(
      api.send<List<dynamic>>('GET', '/api/tasks'),
      throwsA(isA<ApiException>()),
    );
    expect(store.session, isNotNull);
  });
}
