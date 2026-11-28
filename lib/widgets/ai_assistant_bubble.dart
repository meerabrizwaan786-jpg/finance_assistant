import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/strings.dart';
import '../providers/settings_provider.dart';
import '../screens/ai_insights_screen.dart';
import '../screens/ask_ai_screen.dart';

/// Floating AI assistant button shown above the bottom bar on the main tabs.
class AiAssistantBubble extends StatefulWidget {
  const AiAssistantBubble({super.key});

  @override
  State<AiAssistantBubble> createState() => _AiAssistantBubbleState();
}

class _AiAssistantBubbleState extends State<AiAssistantBubble>
    with SingleTickerProviderStateMixin {
  static bool _labelClosed = false; // hide the "Need help?" label for this session
  late final AnimationController _pulse;

  static const _suggestions = [
    'Where am I spending the most?',
    'How can I save Rs. 5,000 this month?',
    'Am I on track with my budgets?',
    'Compare this month with last month',
  ];

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  void _showPanel() {
    setState(() => _labelClosed = true);
    final name = context.read<SettingsProvider>().name ?? '';
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [AppColors.primary, AppColors.blue]),
                    ),
                    child: const Icon(Icons.auto_awesome, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('Hi {0}! Need help with your money?', [name]),
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text(tr('Your AI assistant can explain your spending and give you tips.'),
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheet);
                  _open(const AskAiScreen());
                },
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                icon: const Icon(Icons.chat_outlined),
                label: Text(tr('Ask AI a question')),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheet);
                  _open(const AiInsightsScreen());
                },
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                icon: const Icon(Icons.insights),
                label: Text(tr('Get spending insights')),
              ),
              const SizedBox(height: 16),
              Text(tr('Try asking'),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in _suggestions)
                    ActionChip(
                      avatar: const Icon(Icons.chat_bubble_outline, size: 16, color: AppColors.primary),
                      label: Text(tr(s)),
                      onPressed: () {
                        Navigator.pop(sheet);
                        _open(AskAiScreen(initialQuestion: tr(s)));
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!_labelClosed)
          Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(20),
            color: Theme.of(context).colorScheme.surface,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _showPanel,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tr('Need help? Ask AI'),
                        style: TextStyle(fontWeight: FontWeight.w600, color: context.strongText)),
                    const SizedBox(width: 2),
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => setState(() => _labelClosed = true),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.close, size: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (!_labelClosed) const SizedBox(width: 8),
        ScaleTransition(
          scale: Tween(begin: 1.0, end: 1.08).animate(
            CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
          ),
          child: Material(
            shape: const CircleBorder(),
            elevation: 6,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _showPanel,
              child: Ink(
                width: 54,
                height: 54,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [AppColors.primary, AppColors.blue],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Tooltip(
                  message: tr('AI assistant'),
                  child: const Icon(Icons.auto_awesome, color: Colors.white, size: 26),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
