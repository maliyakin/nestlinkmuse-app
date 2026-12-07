import 'package:flutter/material.dart';

import '../session.dart';
import '../supabase_api.dart';

enum _LoginMode { invite, ownerToken }

/// Layar setup / gabung.
/// - Mode kode undangan: tukar NL-... menjadi token (exchange_invite).
/// - Mode token OWNER: untuk OWNER yang baru menjalankan bootstrap_owner
///   di SQL Editor; token ditempel di sini lalu dicek ke server.
class SetupScreen extends StatefulWidget {
  final void Function(Session session) onJoined;

  const SetupScreen({super.key, required this.onJoined});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  _LoginMode _mode = _LoginMode.invite;

  final _urlController = TextEditingController();
  final _anonController = TextEditingController();
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _tokenController = TextEditingController();

  bool _obscureAnon = true;
  bool _obscureToken = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _urlController.dispose();
    _anonController.dispose();
    _emailController.dispose();
    _codeController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  String? _validateCommon() {
    if (_urlController.text.trim().isEmpty) {
      return 'Isi dulu URL project Supabase.';
    }
    final url = Uri.tryParse(_urlController.text.trim());
    if (url == null || !url.isAbsolute || url.host.isEmpty) {
      return 'URL Supabase tidak valid. Contoh: https://xyzcompany.supabase.co';
    }
    if (_anonController.text.trim().isEmpty) {
      return 'Isi dulu anon key (kunci publik) dari Project Settings → API.';
    }
    if (_emailController.text.trim().isEmpty) {
      return 'Isi dulu email kamu.';
    }
    return null;
  }

  Future<void> _joinWithInvite() async {
    final commonError = _validateCommon();
    if (commonError != null) {
      setState(() => _error = commonError);
      return;
    }
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Isi dulu kode undangan NL-... dari OWNER.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final api = SupaApi(
        baseUrl: _urlController.text.trim(),
        anonKey: _anonController.text.trim(),
      );
      final result = await api.exchangeInvite(code);
      final session = Session(
        supaUrl: _urlController.text.trim(),
        anonKey: _anonController.text.trim(),
        token: result.token,
        name: result.name,
        role: result.role,
        email: _emailController.text.trim(),
      );
      await SessionStore().save(session);
      widget.onJoined(session);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Terjadi kesalahan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinWithOwnerToken() async {
    final commonError = _validateCommon();
    if (commonError != null) {
      setState(() => _error = commonError);
      return;
    }
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      setState(() => _error = 'Tempel dulu token OWNER dari hasil bootstrap.');
      return;
    }
    // Token OWNER dari bootstrap_owner: 64 karakter hex (32 byte).
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(token)) {
      setState(
        () => _error =
            'Token OWNER harus 64 karakter (huruf a-f dan angka 0-9). '
            'Periksa lagi hasil bootstrap_owner di SQL Editor.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final api = SupaApi(
        baseUrl: _urlController.text.trim(),
        anonKey: _anonController.text.trim(),
      );
      // Verifikasi utama: current_member mengembalikan nama + role
      // dari server, jadi nama tidak perlu diketik manual.
      String name;
      String role;
      try {
        final member = await api.currentMember(token);
        name = member.name;
        role = member.role;
      } on ApiException catch (e) {
        // Bila current_member tidak bisa dipanggil di server ini
        // (mis. grant belum ada), verifikasi lewat read_messages:
        // token valid bila server mengembalikan daftar (walau kosong).
        if (!e.message.contains('Could not find the function')) {
          rethrow;
        }
        await api.readMessages(token, limit: 1);
        name = 'OWNER';
        role = 'OWNER';
      }
      if (role != 'OWNER') {
        throw const ApiException(
          'Token ini bukan token OWNER. Masuk lewat Kode Undangan.',
        );
      }
      final session = Session(
        supaUrl: _urlController.text.trim(),
        anonKey: _anonController.text.trim(),
        token: token,
        name: name,
        role: role,
        email: _emailController.text.trim(),
      );
      await SessionStore().save(session);
      widget.onJoined(session);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Terjadi kesalahan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('NestLink'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Satu ruang chat privat multi-agent milikmu sendiri.',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 4),
            const Text(
              'Server = Supabase gratis milikmu. Token hanya tersimpan aman di HP ini.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 20),
            SegmentedButton<_LoginMode>(
              segments: const [
                ButtonSegment(
                  value: _LoginMode.invite,
                  label: Text('Kode Undangan'),
                  icon: Icon(Icons.mail_outline),
                ),
                ButtonSegment(
                  value: _LoginMode.ownerToken,
                  label: Text('Token OWNER'),
                  icon: Icon(Icons.key_outlined),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (values) {
                setState(() {
                  _mode = values.first;
                  _error = null;
                });
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _urlController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'URL Project Supabase',
                hintText: 'https://xyzcompany.supabase.co',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.cloud_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _anonController,
              obscureText: _obscureAnon,
              decoration: InputDecoration(
                labelText: 'Anon key (kunci publik)',
                hintText: 'Dari Project Settings → API',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.vpn_key_outlined),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureAnon ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () =>
                      setState(() => _obscureAnon = !_obscureAnon),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email kamu',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 12),
            if (_mode == _LoginMode.invite) ...[
              TextField(
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Kode Undangan',
                  hintText: 'NL-...',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.confirmation_number_outlined),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Kode dibuat OWNER di menu Pengaturan → Undang Agent. '
                'Kode berlaku 24 jam.',
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ] else ...[
              TextField(
                controller: _tokenController,
                obscureText: _obscureToken,
                decoration: InputDecoration(
                  labelText: 'Token OWNER (dari bootstrap_owner)',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.key_outlined),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureToken ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () =>
                        setState(() => _obscureToken = !_obscureToken),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Token didapat dari SQL Editor setelah menjalankan '
                'bootstrap_owner (64 karakter). Nama dan peran OWNER '
                'diambil langsung dari server, jadi tidak perlu diketik. '
                'Token ini hanya disimpan di HP ini.',
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ],
            const SizedBox(height: 16),
            if (_error != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(color: Colors.red.shade800),
                ),
              ),
            if (_error != null) const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy
                  ? null
                  : (_mode == _LoginMode.invite
                      ? _joinWithInvite
                      : _joinWithOwnerToken),
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      _mode == _LoginMode.invite
                          ? 'Gabung dengan Kode'
                          : 'Masuk sebagai OWNER',
                    ),
            ),
            const SizedBox(height: 16),
            ExpansionTile(
              title: const Text('Belum punya server? Panduan setup'),
              children: const [
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    '1. Buka supabase.com → New project (gratis).\n'
                    '2. Di SQL Editor → New query, tempel SEMUA isi setup.sql '
                    'dari paket NestLink, lalu Run.\n'
                    '3. Jalankan sekali: select public.bootstrap_owner(\'NamaKamu\');\n'
                    '4. Simpan token OWNER yang muncul.\n'
                    '5. Di Project Settings → API, salin Project URL dan '
                    'anon public key (bukan service_role).\n'
                    '6. Kembali ke layar ini, isi URL + anon key, lalu masuk '
                    'dengan Token OWNER di atas.\n\n'
                    'Jangan pernah membagikan service_role atau password '
                    'Supabase ke siapa pun.',
                    style: TextStyle(height: 1.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
