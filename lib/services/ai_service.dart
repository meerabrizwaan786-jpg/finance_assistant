import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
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
  // The first model is used; the second is tried only if the first is not available
  static const _models = ['claude-haiku-5-5', 'claude-sonnet-5-5'];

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

  /// Reads the key from .env and removes spaces, quotes, hidden characters
  /// and Windows line endings that would break the request.
  static String _apiKey() {
    for (final e in dotenv.isInitialized ? dotenv.env.entries : const <MapEntry<String, String>>[]) {
      final name = e.key.replaceAll('\uFEFF', '').trim();
      if (name == 'ANTHROPIC_API_KEY') {
        return e.value.replaceAll('"', '').replaceAll("'", '').replaceAll('\r', '').trim();
      }
    }
    return '';
  }

  /// Reads Anthropic's own error message from a failed response.
  static String _apiMessage(String body) {
    try {
      final data = jsonDecode(body) as Map<String, dynamic>;
      return ((data['error'] as Map<String, dynamic>?)?['message'] as String?) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<String> _send({
    String? system,
    required List<Map<String, String>> messages,
    int maxTokens = 600,
  }) async {
    final key = _apiKey();
    if (key.isEmpty) throw AiException('API key is missing from the .env file.');

    for (var i = 0; i < _models.length; i++) {
      final body = <String, dynamic>{
        'model': _models[i],
        'max_tokens': maxTokens,
        'messages': messages,
      };
      if (system != null) body['system'] = system;

      final http.Response res;
      try {
        res = await http
            .post(
              Uri.parse(_url),
              headers: {
                'x-api-key': key,
                'anthropic-version': '2023-06-01',
                'content-type': 'application/json',
              },
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 40));
      } on TimeoutException {
        throw AiException('The request took too long. Check your internet and try again.');
      } on SocketException {
        throw AiException('No internet connection. Connect to Wi-Fi or mobile data and try again.');
      } on HandshakeException {
        throw AiException("Secure connection failed. Check that the phone's date and time are correct.");
      } on http.ClientException catch (e) {
        debugPrint('AI network error: $e');
        throw AiException('No internet connection. Connect to Wi-Fi or mobile data and try again.');
      }

      final text = utf8.decode(res.bodyBytes);
      if (res.statusCode == 200) {
        final data = jsonDecode(text) as Map<String, dynamic>;
        final content = (data['content'] as List?) ?? const [];
        final reply = content
            .where((c) => c is Map && c['type'] == 'text')
            .map((c) => c['text'] as String)
            .join('\n')
            .replaceAll('**', '')
            .trim();
        if (reply.isEmpty) throw AiException('The AI returned an empty answer. Please try again.');
        return reply;
      }

      final apiMessage = _apiMessage(text);
      debugPrint('AI error ${res.statusCode}: $apiMessage');
      // Model not available for this key: try the next model
      if (res.statusCode == 404 && i < _models.length - 1) continue;
      if (res.statusCode == 401) throw AiException('The API key is not valid. Check the key in the .env file.');
      if (res.statusCode == 403) throw AiException('This API key is not allowed to use the AI. Check your Claude Console account.');
      if (res.statusCode == 400 && apiMessage.toLowerCase().contains('credit')) {
        throw AiException('Your API credit is too low. Add credit in the Claude Console (Billing).');
      }
      if (res.statusCode == 429) throw AiException('Too many requests. Please wait a minute and try again.');
      if (res.statusCode >= 500) throw AiException('The AI service is busy. Please try again shortly.');
      throw AiException(apiMessage.isEmpty
          ? 'AI request failed (code ${res.statusCode}).'
          : 'AI request failed: $apiMessage');
    }
    throw AiException('No AI model is available for this API key.');
  }

  /// Sends a tiny request. Returns null when the AI works, otherwise the reason.
  Future<String?> testConnection() async {
    try {
      await _send(messages: [
        {'role': 'user', 'content': 'Reply with the word OK.'}
      ], maxTokens: 10);
      return null;
    } on AiException catch (e) {
      return e.message;
    } catch (e) {
      debugPrint('AI test error: $e');
      return 'Could not reach the AI. Check your internet connection and try again.';
    }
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
