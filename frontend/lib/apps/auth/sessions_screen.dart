import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/services/api/auth_api.dart';

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  List<UserAuthSession> _sessions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sessions = await AuthApi.listSessions();
    if (!mounted) return;
    setState(() {
      _sessions = sessions;
      _loading = false;
    });
  }

  Future<void> _revoke(UserAuthSession session) async {
    if (session.current) return;
    final result = await AuthApi.revokeSession(session.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Session revoked' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Active sessions')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _sessions.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (_, i) {
                final s = _sessions[i];
                return ListTile(
                  title: Text(s.deviceInfo),
                  subtitle: Text(s.lastActiveAt?.toLocal().toString() ?? 'Unknown'),
                  trailing: s.current
                      ? const Chip(label: Text('This device'))
                      : TextButton(onPressed: () => _revoke(s), child: const Text('Revoke')),
                );
              },
            ),
    );
  }
}
