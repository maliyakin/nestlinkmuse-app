import 'package:flutter/material.dart';

import 'screens/chat_screen.dart';
import 'screens/setup_screen.dart';
import 'session.dart';

void main() {
  runApp(const NestLinkApp());
}

class NestLinkApp extends StatelessWidget {
  const NestLinkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NestLink',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const RootPage(),
    );
  }
}

/// Memutuskan layar awal: chat bila sesi tersimpan, setup bila belum.
class RootPage extends StatefulWidget {
  const RootPage({super.key});

  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> {
  final _store = SessionStore();
  Session? _session;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    Session? session;
    try {
      session = await _store.load();
    } catch (_) {
      // Secure storage tidak tersedia: anggap belum ada sesi.
      session = null;
    }
    if (!mounted) return;
    setState(() {
      _session = session;
      _loading = false;
    });
  }

  void _onJoined(Session session) {
    setState(() => _session = session);
  }

  void _onLoggedOut() {
    setState(() => _session = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final session = _session;
    if (session == null) {
      return SetupScreen(onJoined: _onJoined);
    }
    return ChatScreen(session: session, onLoggedOut: _onLoggedOut);
  }
}
