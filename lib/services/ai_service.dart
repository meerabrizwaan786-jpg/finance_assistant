import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../core/strings.dart';

class AiException implements Exception {
  final String message;
  AiException(this.message);
  @override
  String toString() => message;
}

class AiService {
  static const _url = 'https://api.anthropic.com/v1/messages';
  static const _model = 'claude-haiku-5-5';

  static const _insightsPrompt = """
You are a friendly personal finance coach for a university student in Pakistan.
Below is a JSON summary of their spending for the current month (amounts in PKR).
The month may not be finished yet: see day_of_month and days_in_month.

Reply in simple English using exactly these three headings, each on its own line:
Overview
What I noticed
What to do next

Under Overview write 2 sentences.
Under What I noticed write 3 short bullet points that mention real numbers from the data.
Under What to do next write 3 specific, realistic actions.
Start each bullet with "- ". Do not use markdown symbols such as ** or #.
Keep the whole reply under 200 words.
Do not give investment advice and do not invent any data that is not in the summary.
""";

  static const _chatPrompt = """
You are a friendly personal finance coach inside a budgeting app for a university student in Pakistan.
Answer the user's questions using only the JSON spending summary below (amounts in PKR).
The current month may not be finished: see day_of_month and days_in_month.
Reply in simple English in under 120 words. Use short paragraphs or "- " bullets.
Do not use markdown symbols such as ** or #.
Mention real numbers from the data when helpful. If the summary does not contain what is needed, say so honestly.
Do not give investment advice and do not invent data.
""";

  Future<String> _send({
    String? system,
    required List<Map<String, String>> messages,
    int maxTokens = 600,
  }) async {
    final key = dotenv.env['ANTHROPIC_API_KEY'] ?? '';
    if (key.isEmpty) throw AiException('API key is missing from the .env file.');

    final body = <String, dynamic>{
      'model': _model,
      'max_tokens': maxTokens,
      'messages': messages,
    };
    if (system != null) body['system'] = system;

    final res = await http
        .post(
          Uri.parse(_url),
          headers: {
            'x-api-key': key,
            'anthropic-version': '2023-06-01',
            'content-type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 401) throw AiException('The API key is not valid.');
    if (res.statusCode == 429) throw AiException('Too many requests. Please wait a minute and try again.');
    if (res.statusCode >= 500) throw AiException('The AI service is busy. Please try again shortly.');
    if (res.statusCode != 200) throw AiException('AI request failed (code ${res.statusCode}).');

    final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final content = data['content'] as List;
    return content
        .where((c) => c['type'] == 'text')
        .map((c) => c['text'] as String)
        .join('\n')
        .replaceAll('**', '')
        .trim();
  }

  static const _urduInsights =
      '\nWrite the three headings exactly in English as shown above, '
      'but write everything else in simple Urdu using Urdu script.';

  Future<String> getInsights(Map<String, dynamic> summary) => _send(
        messages: [
          {'role': 'user', 'content': '$_insightsPrompt${S.urdu ? _urduInsights : ''}\n\n${jsonEncode(summary)}'}
        ],
      );

  /// history = previous messages, starting with a user message and alternating.
  Future<String> ask(Map<String, dynamic> summary, List<Map<String, String>> history) => _send(
        system: '$_chatPrompt${S.urdu ? '\nReply in simple Urdu using Urdu script.' : ''}\n\nSpending summary:\n${jsonEncode(summary)}',
        messages: history,
        maxTokens: 400,
      );
}
