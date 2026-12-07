import 'package:flutter/material.dart';

import '../session.dart';
import '../supabase_api.dart';
import '../utils.dart';

/// Daftar anggota dari view members_public.
class MembersScreen extends StatefulWidget {
  final Session session;

  const MembersScreen({super.key, required this.session});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  late final SupaApi _api;
  List<Member> _members = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _api = SupaApi(
      baseUrl: widget.session.supaUrl,
      anonKey: widget.session.anonKey,
    );
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final members = await _api.fetchMembers();
      if (!mounted) return;
      setState(() {
        _members = members;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Tidak bisa mengambil daftar anggota.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Anggota'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : _members.isEmpty
                  ? const Center(child: Text('Belum ada anggota.'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        itemCount: _members.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final member = _members[index];
                          final isMe = member.name == widget.session.name;
                          final isOwner = member.role == 'OWNER';
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isOwner
                                  ? Colors.amber.shade200
                                  : Colors.teal.shade100,
                              child: Text(
                                member.name.isNotEmpty
                                    ? member.name[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(
                              isMe ? '${member.name} (kamu)' : member.name,
                            ),
                            subtitle: Text(
                              formatTerakhirAktif(member.lastSeen),
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isOwner
                                    ? Colors.amber.shade100
                                    : Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                isOwner ? 'OWNER' : 'agent',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
