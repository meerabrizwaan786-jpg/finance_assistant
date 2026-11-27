import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class AiException implements Exception {
  final String message;
  AiException(this.message);
  @override
  String toString() => message;
}

class AiService {
  static const _url = 'https://api.anthropic.com/v1/messages';
  static const _model = 'claude-haiku-5-5';

  static const _prompt = """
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

  Future<String> getInsights(Map<String, dynamic> summary) async {
    final key = dotenv.env['ANTHROPIC_API_KEY'] ?? '';
    if (key.isEmpty) throw AiException('API key is missing from the .env file.');

    final res = await http
        .post(
          Uri.parse(_url),
          headers: {
            'x-api-key': key,
            'anthropic-version': '2023-06-01',
            'content-type': 'application/json',
          },
          body: jsonEncode({
            'model': _model,
            'max_tokens': 600,
            'messages': [
              {'role': 'user', 'content': '$_prompt\n\n${jsonEncode(summary)}'}
            ],
          }),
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
        .trim();
  }
}
