import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Session {
  const Session({
    required this.email,
    required this.accessToken,
    required this.refreshToken,
  });

  factory Session.fromJson(Map<String, dynamic> json) => Session(
    email: json['email'] as String,
    accessToken: json['accessToken'] as String,
    refreshToken: json['refreshToken'] as String,
  );

  final String email;
  final String accessToken;
  final String refreshToken;

  Map<String, dynamic> toJson() => {
    'email': email,
    'accessToken': accessToken,
    'refreshToken': refreshToken,
  };
}

/// Remembers who is signed in, encrypted by Windows for the current user.
class SessionStore {
  SessionStore({this._key = 'session'});

  final String _key;
  final _storage = const FlutterSecureStorage();

  Future<Session?> read() async {
    try {
      final json = await _storage.read(key: _key);
      return json == null
          ? null
          : Session.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } on Exception {
      // Unreadable data only means signing in again.
      return null;
    }
  }

  Future<void> write(Session session) =>
      _storage.write(key: _key, value: jsonEncode(session.toJson()));

  Future<void> clear() => _storage.delete(key: _key);
}
