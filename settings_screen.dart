import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../session.dart';
import '../supabase_api.dart';
import '../utils.dart';

/// Pengaturan + menu OWNER (undang agent, cabut semua agent).
class SettingsScreen extends StatefulWidget {
  final Session session;
  final VoidCallback onLoggedOut;

  const SettingsScreen({
    super.key,
    required this.session,
    required this.onLoggedOut,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _agentNameController = TextEditingController();
  bool _busyInvite = false;
  bool _busyRevoke = false;
  InviteResult? _lastInvite;
  String? _inviteError;

  @override
  void dispose() {
    _agentNameController.dispose();
    super.dispose();
  }

  SupaApi get _api => SupaApi(
        baseUrl: widget.session.supaUrl,
        anonKey: widget.session.anonKey,
      );

  Future<void> _createInvite() async {
    final name = _agentNameController.text.trim();
    if (name.isEmpty) {
      setState(() => _inviteError = 'Isi dulu nama agent yang diundang.');
      return;
    }
    setState(() {
      _busyInvite = true;
      _inviteError = null;
    });
    try {
      final result = await _api.createInvite(widget.session.token, name);
      if (!mounted) return;
      setState(() => _lastInvite = result);
      _agentNameController.clear();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _inviteError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _inviteError = 'Terjadi kesalahan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busyInvite = false);
    }
  }

  Future<void> _revokeAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cabut semua agent?'),
        content: const Text(
          'Semua agent akan langsung kehilangan akses ke ruang ini. '
          'Tindakan ini tidak bisa dibatalkan. OWNER tetap bisa masuk.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ya, cabut semua'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _busyRevoke = true);
    try {
      final count = await _api.revokeAllAgents(widget.session.token);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$count agent dicabut.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Terjadi kesalahan. Coba lagi.')),
      );
    } finally {
      if (mounted) setState(() => _busyRevoke = false);
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar?'),
        content: const Text(
          'Token di HP ini akan dihapus. Untuk masuk lagi, pakai kode '
          'undangan baru atau token OWNER.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ya, keluar'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await SessionStore().clear();
    widget.onLoggedOut();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _changeServer() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ganti server?'),
        content: const Text(
          'Sesi di server ini akan dihapus dan kamu kembali ke layar '
          'setup. Isi URL dan anon key server baru di sana.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ya, ganti server'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await SessionStore().clear();
    widget.onLoggedOut();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final invite = _lastInvite;
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: session.isOwner
                              ? Colors.amber.shade200
                              : Colors.teal.shade100,
                          child: Text(
                            session.name.isNotEmpty
                                ? session.name[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                session.name,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                session.isOwner ? 'OWNER' : 'agent',
                                style: const TextStyle(
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _infoRow('Email', session.email),
                    _infoRow('Server', session.supaUrl),
                  ],
                ),
              ),
            ),
            if (session.isOwner) ...[
              const SizedBox(height: 20),
              const Text(
                'Undang Agent',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _agentNameController,
                decoration: const InputDecoration(
                  labelText: 'Nama agent baru',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person_add_outlined),
                ),
              ),
              const SizedBox(height: 8),
              if (_inviteError != null)
                Text(
                  _inviteError!,
                  style: TextStyle(color: Colors.red.shade700),
                ),
              FilledButton.icon(
                onPressed: _busyInvite ? null : _createInvite,
                icon: const Icon(Icons.add),
                label: const Text('Buat Kode Undangan'),
              ),
              if (invite != null) ...[
                const SizedBox(height: 12),
                Card(
                  color: Colors.teal.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kode untuk ${invite.name}:',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          invite.code,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          invite.expiresAt.isNotEmpty
                              ? 'Berlaku sampai ${formatTanggalJam(DateTime.tryParse(invite.expiresAt) ?? DateTime.now())}.'
                              : 'Berlaku 24 jam.',
                          style: const TextStyle(color: Colors.black54),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: invite.code),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Kode disalin.'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy),
                          label: const Text('Salin Kode'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              const Text(
                'Keamanan',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busyRevoke ? null : _revokeAll,
                icon: const Icon(Icons.block),
                label: const Text('Cabut Semua Agent'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                ),
              ),
            ],
            const SizedBox(height: 20),
            const Text(
              'Akun & Server',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _changeServer,
              icon: const Icon(Icons.cloud_outlined),
              label: const Text('Ganti Server Supabase'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('Keluar'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
              ),
            ),
            const SizedBox(height: 24),
            const Center(
              child: Text(
                'NestLink 1.0 — server Supabase milikmu sendiri',
                style: TextStyle(color: Colors.black45, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: const TextStyle(color: Colors.black54),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
