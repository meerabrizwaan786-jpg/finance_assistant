import 'package:flutter/material.dart';
import '../core/strings.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../providers/budget_provider.dart';
import '../providers/insights_provider.dart';
import '../providers/transaction_provider.dart';
import '../services/ai_service.dart';

class AskAiScreen extends StatefulWidget {
  final String? initialQuestion; // sent automatically when the screen opens

  const AskAiScreen({super.key, this.initialQuestion});

  @override
  State<AskAiScreen> createState() => _AskAiScreenState();
}

class _AskAiScreenState extends State<AskAiScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  final _ai = AiService();
  final List<({String role, String text})> _messages = [];
  bool _loading = false;
  String? _error; // shown as a red bubble with Retry
  String? _failedQuestion;

  static const _suggestions = [
    'Where am I spending the most?',
    'How can I save Rs. 5,000 this month?',
    'Am I on track with my budgets?',
    'Compare this month with last month',
  ];

  @override
  void initState() {
    super.initState();
    final q = widget.initialQuestion;
    if (q != null && q.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _send(q));
    }
  }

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
            duration: Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send(String text) async {
    final q = text.trim();
    if (q.isEmpty || _loading) return;

    final tx = context.read<TransactionProvider>();
    final budgets = context.read<BudgetProvider>();
    final ins = context.read<InsightsProvider>();
    setState(() {
      _messages.add((role: 'user', text: q));
      _loading = true;
      _error = null;
      _failedQuestion = null;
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
      // Keep the question visible with an error and a Retry button
      setState(() {
        _messages.removeLast();
        _failedQuestion = q;
        _error = e is AiException
            ? tr(e.message)
            : tr('Could not reach the AI. Check your internet and try again.');
      });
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
        margin: EdgeInsets.symmetric(vertical: 4),
        padding: EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isUser ? AppColors.primary : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: Offset(0, 2)),
          ],
        ),
        child: SelectableText(
          m.text,
          style: TextStyle(color: isUser ? Colors.white : Theme.of(context).colorScheme.onSurface, height: 1.4),
        ),
      ),
    );
  }

  Widget _intro() {
    return ListView(
      padding: EdgeInsets.all(24),
      children: [
        SizedBox(height: 24),
        CircleAvatar(
          radius: 36,
          backgroundColor: context.softBg,
          child: Icon(Icons.auto_awesome, color: AppColors.primary, size: 34),
        ),
        SizedBox(height: 16),
        Text(tr('Ask anything about your spending'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.strongText)),
        SizedBox(height: 8),
        Text(tr('Answers are based on your monthly totals. Notes and single transactions are never sent.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _suggestions)
              ActionChip(
                avatar: Icon(Icons.chat_bubble_outline, size: 16),
                label: Text(tr(s)),
                onPressed: () => _send(tr(s)),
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
        title: Text(tr('Ask AI')),
        actions: [
          if (_messages.isNotEmpty)
            IconButton(
              icon: Icon(Icons.refresh),
              tooltip: tr('New chat'),
              onPressed: _loading ? null : () => setState(_messages.clear),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: (_messages.isEmpty && _failedQuestion == null && !_loading)
                ? _intro()
                : ListView(
                    controller: _scroll,
                    padding: EdgeInsets.all(16),
                    children: [
                      for (final m in _messages) _bubble(m),
                      if (_failedQuestion != null) _bubble((role: 'user', text: _failedQuestion!)),
                      if (_error != null && !_loading)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.all(12),
                            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.error_outline, color: Theme.of(context).colorScheme.onErrorContainer),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(_error!,
                                          style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer)),
                                    ),
                                  ],
                                ),
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: TextButton.icon(
                                    onPressed: () {
                                      final q = _failedQuestion;
                                      setState(() {
                                        _failedQuestion = null;
                                        _error = null;
                                      });
                                      if (q != null) _send(q);
                                    },
                                    icon: const Icon(Icons.refresh),
                                    label: Text(tr('Retry')),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (_loading)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                                SizedBox(width: 10),
                                Text(tr('Thinking...')),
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
              padding: EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: tr('Ask a question...'),
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _loading ? null : () => _send(_ctrl.text),
                    icon: Icon(Icons.send),
                    tooltip: tr('Send'),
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
