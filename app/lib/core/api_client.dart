import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session_store.dart';

const _apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://127.0.0.1:5080',
);

final sessionStoreProvider = Provider<SessionStore>((ref) => SessionStore());

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    Dio(
      BaseOptions(
        baseUrl: _apiUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 20),
      ),
    ),
    ref.watch(sessionStoreProvider),
  ),
);

/// A failed request, with a message that can be shown to the user.
class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Talks to the server and keeps the sign-in fresh.
class ApiClient {
  ApiClient(this._dio, this._store);

  final Dio _dio;
  final SessionStore _store;
  Session? _session;
  Future<void>? _refreshing;

  /// Called when the server no longer accepts the saved sign-in.
  void Function()? onSessionExpired;

  Future<Session?> restore() async => _session = await _store.read();

  Future<void> register(String email, String password) => _guard(
    () => _dio.post<void>(
      '/api/auth/register',
      data: {'email': email, 'password': password},
    ),
  );

  Future<Session> signIn(String email, String password) async {
    final response = await _guard(
      () => _dio.post<Map<String, dynamic>>(
        '/api/auth/login',
        data: {'email': email, 'password': password},
      ),
      unauthorized: 'Email or password is incorrect.',
    );
    final session = Session.fromJson({...response.data!, 'email': email});
    await _store.write(session);
    return _session = session;
  }

  Future<void> signOut() async {
    _session = null;
    await _store.clear();
  }

  Future<T> send<T>(String method, String path, {Object? body}) async {
    final response = await _guard(() async {
      final token = _session?.accessToken;
      try {
        return await _request<T>(method, path, body);
      } on DioException catch (e) {
        if (e.response?.statusCode != 401) rethrow;
      }
      // Another request may already have replaced the expired token.
      if (_session?.accessToken == token) {
        await (_refreshing ??= _refresh().whenComplete(
          () => _refreshing = null,
        ));
      }
      return _request<T>(method, path, body);
    });
    return response.data as T;
  }

  Future<Response<T>> _request<T>(String method, String path, Object? body) =>
      _dio.request<T>(
        path,
        data: body,
        options: Options(
          method: method,
          headers: {'Authorization': 'Bearer ${_session?.accessToken}'},
        ),
      );

  Future<void> _refresh() async {
    final old = _session;
    if (old == null) return;
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/auth/refresh',
        data: {'refreshToken': old.refreshToken},
      );
      // Signed out while waiting: don't bring the session back.
      if (_session != old) return;
      _session = Session.fromJson({...response.data!, 'email': old.email});
      await _store.write(_session!);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 && _session == old) {
        await signOut();
        onSessionExpired?.call();
      }
      rethrow;
    }
  }

  Future<T> _guard<T>(
    Future<T> Function() request, {
    String unauthorized = 'Your sign-in has expired. Sign in again.',
  }) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException(_describe(e, unauthorized));
    }
  }

  static String _describe(DioException e, String unauthorized) {
    final response = e.response;
    if (response == null) {
      return "Can't reach the server. Check that it is running, then try again.";
    }
    final data = response.data;
    if (response.statusCode == 400 && data is Map && data['errors'] is Map) {
      final errors = data['errors'] as Map;
      // The email doubles as the user name; one message about it is enough.
      if (errors.containsKey('DuplicateUserName')) {
        return 'An account with this email already exists. Sign in instead.';
      }
      return errors.values.expand((e) => e as List).join('\n');
    }
    return switch (response.statusCode) {
      401 => unauthorized,
      404 => 'This item no longer exists. Refresh to see the latest.',
      429 => 'Too many attempts. Wait a minute, then try again.',
      _ => 'The server had a problem. Try again.',
    };
  }
}
