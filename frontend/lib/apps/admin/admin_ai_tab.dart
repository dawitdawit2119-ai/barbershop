import 'package:flutter/material.dart';
import '../../core/services/api/admin_api.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../l10n/app_localizations.dart';

class AdminAiTab extends StatefulWidget {
  const AdminAiTab({super.key});

  @override
  State<AdminAiTab> createState() => _AdminAiTabState();
}

class _AdminAiTabState extends State<AdminAiTab> {
  final _promptController = TextEditingController();
  String? _answer;
  bool _loading = false;
  String? _error;

  static const _suggestions = [
    'What was revenue across branches this week?',
    'Which barber has the highest utilization today?',
    'Summarize low stock inventory risks',
    'Any no-shows or cancellations trending up?',
  ];

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  Future<void> _ask([String? preset]) async {
    final prompt = (preset ?? _promptController.text).trim();
    if (prompt.isEmpty) return;
    _promptController.text = prompt;
    setState(() {
      _loading = true;
      _answer = null;
      _error = null;
    });
    final answer = await AdminApi.queryOwnerAssistant(prompt);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (answer == null) {
        _error = 'Assistant unavailable. Try again or check your connection.';
      } else {
        _answer = answer;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n?.ownerAiHint ?? 'Ask about revenue, branches, or staffing.'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _suggestions
                .map(
                  (s) => ActionChip(
                    label: Text(s, style: const TextStyle(fontSize: 11)),
                    onPressed: _loading ? null : () => _ask(s),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _promptController,
            maxLines: 3,
            decoration: InputDecoration(hintText: l10n?.ownerAiHint ?? 'Ask a question…'),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: KemekemColors.gold),
            onPressed: _loading ? null : _ask,
            child: _loading
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l10n?.askAssistant ?? 'Ask'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            KErrorBanner(message: _error!, onRetry: _ask),
          ],
          if (_answer != null) ...[
            const SizedBox(height: 16),
            Expanded(child: SingleChildScrollView(child: Text(_answer!))),
          ] else if (!_loading && _error == null)
            const Expanded(
              child: KEmptyState(
                icon: Icons.auto_awesome,
                title: 'Owner assistant',
                description: 'Pick a suggestion or type a question about shop performance.',
              ),
            ),
        ],
      ),
    );
  }
}
