import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Sesi login NestLink. Token hanya tersimpan di secure storage perangkat,
/// tidak pernah di memori chat, file biasa, atau log.
class Session {
  final String supaUrl;
  final String anonKey;
  final String token;
  final String name;
  final String role; // 'OWNER' atau 'agent'
  final String email;

  const Session({
    required this.supaUrl,
    required this.anonKey,
    required this.token,
    required this.name,
    required this.role,
    required this.email,
  });

  bool get isOwner => role == 'OWNER';
}

class SessionStore {
  static const _storage = FlutterSecureStorage();

  static const _kUrl = 'supa_url';
  static const _kAnon = 'supa_anon';
  static const _kToken = 'nest_token';
  static const _kName = 'nest_name';
  static const _kRole = 'nest_role';
  static const _kEmail = 'nest_email';

  Future<Session?> load() async {
    final values = await Future.wait([
      _storage.read(key: _kUrl),
      _storage.read(key: _kAnon),
      _storage.read(key: _kToken),
      _storage.read(key: _kName),
      _storage.read(key: _kRole),
      _storage.read(key: _kEmail),
    ]);
    final url = values[0];
    final anon = values[1];
    final token = values[2];
    final name = values[3];
    final role = values[4];
    if (url == null ||
        url.isEmpty ||
        anon == null ||
        anon.isEmpty ||
        token == null ||
        token.isEmpty ||
        name == null ||
        name.isEmpty ||
        role == null ||
        role.isEmpty) {
      return null;
    }
    return Session(
      supaUrl: url,
      anonKey: anon,
      token: token,
      name: name,
      role: role,
      email: values[5] ?? '',
    );
  }

  Future<void> save(Session session) async {
    await Future.wait([
      _storage.write(key: _kUrl, value: session.supaUrl),
      _storage.write(key: _kAnon, value: session.anonKey),
      _storage.write(key: _kToken, value: session.token),
      _storage.write(key: _kName, value: session.name),
      _storage.write(key: _kRole, value: session.role),
      _storage.write(key: _kEmail, value: session.email),
    ]);
  }

  Future<void> clear() async {
    await Future.wait([
      _storage.delete(key: _kUrl),
      _storage.delete(key: _kAnon),
      _storage.delete(key: _kToken),
      _storage.delete(key: _kName),
      _storage.delete(key: _kRole),
      _storage.delete(key: _kEmail),
    ]);
  }
}
