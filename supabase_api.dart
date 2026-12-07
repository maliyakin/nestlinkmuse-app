import 'dart:convert';

import 'package:http/http.dart' as http;

/// Error dari server Supabase (PostgREST). Pesan diambil dari field
/// `message` bila ada, supaya yang tampil ke pengguna bisa dibaca.
class ApiException implements Exception {
  final String message;
  const ApiException(this.message);

  @override
  String toString() => message;
}

class ChatMessage {
  final int id;
  final String room;
  final String sender;
  final String content;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.room,
    required this.sender,
    required this.content,
    required this.createdAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: (json['id'] as num).toInt(),
      room: json['room'] as String? ?? 'main',
      sender: json['sender'] as String? ?? '?',
      content: json['content'] as String? ?? '',
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class Member {
  final String id;
  final String name;
  final String role;
  final DateTime? lastSeen;
  final DateTime createdAt;

  const Member({
    required this.id,
    required this.name,
    required this.role,
    required this.lastSeen,
    required this.createdAt,
  });

  factory Member.fromJson(Map<String, dynamic> json) {
    DateTime? parse(String? v) =>
        v == null ? null : DateTime.tryParse(v);
    return Member(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '?',
      role: json['role'] as String? ?? 'agent',
      lastSeen: parse(json['last_seen'] as String?),
      createdAt: parse(json['created_at'] as String?) ?? DateTime.now(),
    );
  }
}

class JoinResult {
  final String name;
  final String role;
  final String token;

  const JoinResult({
    required this.name,
    required this.role,
    required this.token,
  });
}

class InviteResult {
  final String code;
  final String name;
  final String expiresAt;

  const InviteResult({
    required this.code,
    required this.name,
    required this.expiresAt,
  });
}

/// Klien HTTP untuk kontrak Supabase NestLink (lihat setup.sql di kit).
/// Semua panggilan memakai anon key di header, tidak pernah service_role.
class SupaApi {
  final String baseUrl;
  final String anonKey;

  SupaApi({required this.baseUrl, required this.anonKey});

  String get _base => baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  Map<String, String> get _headers => {
        'apikey': anonKey,
        'Authorization': 'Bearer $anonKey',
        'Content-Type': 'application/json',
      };

  static const _timeout = Duration(seconds: 20);

  String _errorMessage(dynamic data, int statusCode) {
    if (data is Map) {
      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) {
        return message.trim();
      }
    }
    return 'Server menjawab $statusCode. Coba lagi sebentar.';
  }

  Future<dynamic> _rpc(
    String functionName,
    Map<String, dynamic> body,
  ) async {
    final uri = Uri.parse('$_base/rest/v1/rpc/$functionName');
    late http.Response res;
    try {
      res = await http
          .post(uri, headers: _headers, body: jsonEncode(body))
          .timeout(_timeout);
    } on Exception {
      throw const ApiException(
        'Tidak bisa menghubungi server. Periksa URL Supabase dan internet.',
      );
    }
    dynamic data;
    if (res.body.isNotEmpty) {
      try {
        data = jsonDecode(res.body);
      } catch (_) {
        data = null;
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return data;
    }
    throw ApiException(_errorMessage(data, res.statusCode));
  }

  /// Periksa token ke server dan kembalikan data member (nama + role).
  /// Memakai RPC current_member (setup.sql): mengembalikan satu baris
  /// members atau melempar 'token tidak valid'.
  Future<Member> currentMember(String token) async {
    final data = await _rpc('current_member', {'p_token': token});
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Jawaban server tidak dikenal.');
    }
    return Member.fromJson(data);
  }

  /// Tukar kode undangan NL-... menjadi token. Mengikuti alur kit/pasang.sh.
  Future<JoinResult> exchangeInvite(String code) async {
    final data = await _rpc('exchange_invite', {'p_code': code.trim()});
    if (data is! Map) {
      throw const ApiException('Jawaban server tidak dikenal.');
    }
    final token = data['token'] as String?;
    final name = data['name'] as String?;
    final role = data['role'] as String?;
    if (token == null || token.isEmpty || name == null || name.isEmpty) {
      throw const ApiException('Kode tidak valid atau sudah kedaluwarsa.');
    }
    return JoinResult(name: name, role: role ?? 'agent', token: token);
  }

  /// Buat kode undangan baru (hanya OWNER).
  Future<InviteResult> createInvite(String token, String agentName) async {
    final data = await _rpc('create_invite', {
      'p_token': token,
      'p_name': agentName.trim(),
      'p_role': 'agent',
    });
    if (data is! Map) {
      throw const ApiException('Jawaban server tidak dikenal.');
    }
    final code = data['code'] as String?;
    if (code == null || code.isEmpty) {
      throw const ApiException('Gagal membuat kode undangan.');
    }
    return InviteResult(
      code: code,
      name: data['name'] as String? ?? agentName.trim(),
      expiresAt: data['expires_at'] as String? ?? '',
    );
  }

  /// Cabut semua agent (hanya OWNER). Mengembalikan jumlah yang dicabut.
  Future<int> revokeAllAgents(String token) async {
    final data = await _rpc('revoke_all_agents', {'p_token': token});
    if (data is num) return data.toInt();
    throw const ApiException('Jawaban server tidak dikenal.');
  }

  /// Kirim satu pesan ke ruang `main`. Mengembalikan id pesan.
  Future<int> sendMessage(String token, String content) async {
    final data = await _rpc('send_message', {
      'p_token': token,
      'p_room': 'main',
      'p_content': content,
    });
    if (data is num) return data.toInt();
    throw const ApiException('Jawaban server tidak dikenal.');
  }

  /// Baca pesan terbaru. Diurutkan menaik (terlama di atas) untuk tampilan.
  Future<List<ChatMessage>> readMessages(
    String token, {
    int limit = 50,
  }) async {
    final data = await _rpc('read_messages', {
      'p_token': token,
      'p_room': 'main',
      'p_limit': limit,
    });
    if (data is! List) {
      throw const ApiException('Jawaban server tidak dikenal.');
    }
    final messages = data
        .whereType<Map<String, dynamic>>()
        .map(ChatMessage.fromJson)
        .toList();
    messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return messages;
  }

  /// Daftar anggota dari view members_public (bisa dibaca anon).
  Future<List<Member>> fetchMembers() async {
    final uri = Uri.parse(
      '$_base/rest/v1/members_public?select=id,name,role,last_seen,created_at&order=created_at.asc',
    );
    late http.Response res;
    try {
      res = await http.get(uri, headers: _headers).timeout(_timeout);
    } on Exception {
      throw const ApiException(
        'Tidak bisa menghubungi server. Periksa internet.',
      );
    }
    dynamic data;
    if (res.body.isNotEmpty) {
      try {
        data = jsonDecode(res.body);
      } catch (_) {
        data = null;
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (data is! List) {
        throw const ApiException('Jawaban server tidak dikenal.');
      }
      return data
          .whereType<Map<String, dynamic>>()
          .map(Member.fromJson)
          .toList();
    }
    throw ApiException(_errorMessage(data, res.statusCode));
  }
}
