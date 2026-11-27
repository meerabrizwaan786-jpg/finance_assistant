import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../providers/budget_provider.dart';
import '../providers/insights_provider.dart';
import '../providers/transaction_provider.dart';
import '../services/ai_service.dart';

class AskAiScreen extends StatefulWidget {
  const AskAiScreen({super.key});

  @override
  State<AskAiScreen> createState() => _AskAiScreenState();
}

class _AskAiScreenState extends State<AskAiScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  final _ai = AiService();
  final List<({String role, String text})> _messages = [];
  bool _loading = false;

  static const _suggestions = [
    'Where am I spending the most?',
    'How can I save Rs. 5,000 this month?',
    'Am I on track with my budgets?',
    'Compare this month with last month',
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send(String text) async {
    final q = text.trim();
    if (q.isEmpty || _loading) return;

    final tx = context.read<TransactionProvider>();
    final budgets = context.read<BudgetProvider>();
    final ins = context.read<InsightsProvider>();
    final messenger = ScaffoldMessenger.of(context);

    setState(() {
      _messages.add((role: 'user', text: q));
      _loading = true;
    });
    _ctrl.clear();
    _scrollDown();

    try {
      // last 9 messages: always starts with a user message
      final recent = _messages.length > 9
          ? _messages.sublist(_messages.length - 9)
          : _messages;
      final answer = await _ai.ask(
        ins.buildSummary(tx, budgets),
        [for (final m in recent) {'role': m.role, 'content': m.text}],
      );
      if (!mounted) return;
      setState(() => _messages.add((role: 'assistant', text: answer)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _messages.removeLast());
      _ctrl.text = q; // keep the question so the user can try again
      messenger.showSnackBar(SnackBar(
        content: Text(e is AiException
            ? e.message
            : 'Could not reach the AI. Check your internet and try again.'),
      ));
    } finally {
      if (mounted) setState(() => _loading = false);
      _scrollDown();
    }
  }

  Widget _bubble(({String role, String text}) m) {
    final isUser = m.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isUser ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 2)),
          ],
        ),
        child: SelectableText(
          m.text,
          style: TextStyle(color: isUser ? Colors.white : Colors.black87, height: 1.4),
        ),
      ),
    );
  }

  Widget _intro() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        const CircleAvatar(
          radius: 36,
          backgroundColor: AppColors.light,
          child: Icon(Icons.auto_awesome, color: AppColors.primary, size: 34),
        ),
        const SizedBox(height: 16),
        const Text('Ask anything about your spending',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.dark)),
        const SizedBox(height: 8),
        Text('Answers are based on your monthly totals. Notes and single transactions are never sent.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _suggestions)
              ActionChip(
                avatar: const Icon(Icons.chat_bubble_outline, size: 16),
                label: Text(s),
                onPressed: () => _send(s),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ask AI'),
        actions: [
          if (_messages.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'New chat',
              onPressed: _loading ? null : () => setState(_messages.clear),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? _intro()
                : ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (final m in _messages) _bubble(m),
                      if (_loading)
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                                SizedBox(width: 10),
                                Text('Thinking...'),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      minLines: 1,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'Ask a question...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _loading ? null : () => _send(_ctrl.text),
                    icon: const Icon(Icons.send),
                    tooltip: 'Send',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
