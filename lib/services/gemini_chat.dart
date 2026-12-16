import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'catalog.dart';

class ChatFailure implements Exception {
  final String message;
  const ChatFailure(this.message);
}

const _replyStyle =
    'Start directly with the answer. Skip greetings, including Namaste, and '
    'introduce yourself only when asked who you are. Ignore greeting patterns '
    'in earlier replies. Answer simple questions in one or two sentences. '
    'Use short plain-text bullets for options, one recommendation per line '
    'with a brief reason, and numbered steps for instructions. Separate '
    'sections with blank lines. Avoid long paragraphs and repeated summaries. '
    'Follow explicit requests for a different format or more detail.';

Map<String, dynamic> chatBody(
    String question, List<Map> history, List<Entry>? library) {
  final turns = <Map>[];
  // Never forward old local conversations. Keep only contiguous opted-in turns.
  for (int i = history.length - 1; i >= 1 && turns.length < 10; i -= 2) {
    final a = history[i], q = history[i - 1];
    if (a['cloud'] != true ||
        q['cloud'] != true ||
        a['withList'] != (library != null) ||
        q['q'] is! String ||
        a['a'] is! String) break;
    turns.insertAll(0, [
      {
        'role': 'user',
        'parts': [
          {'text': q['q']}
        ]
      },
      {
        'role': 'model',
        'parts': [
          {'text': a['a']}
        ]
      }
    ]);
  }
  return {
    'contents': [
      ...turns,
      {
        'role': 'user',
        'parts': [
          {
            'text': library == null
                ? _replyStyle
                : '$_replyStyle\n\nMy List snapshot (up to 40 of ${library.length} entries): ' +
                    jsonEncode([
                      for (final e in library.take(40))
                        {
                          'title': e.title.name,
                          'format': e.title.kind,
                          'status': e.status,
                          'progress': e.progress,
                          'total': e.title.total,
                          'rating': e.score,
                          'favorite': e.favorite
                        }
                    ])
          },
          {'text': question}
        ]
      }
    ],
  };
}

class YumeEndpoint {
  final Uri uri;
  final String publishableKey, token;
  YumeEndpoint(String base, this.publishableKey, this.token)
      : uri = Uri.parse(base).resolve('/functions/v1/yume-ai');
  Map<String, String> get headers => {
        'apikey': publishableKey,
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json; charset=utf-8'
      };
  Future<bool> ready(http.Client client) async {
    try {
      final res = await client
          .post(uri, headers: headers, body: jsonEncode({'probe': true}))
          .timeout(const Duration(seconds: 6));
      return res.statusCode == 200 && jsonDecode(res.body)['ready'] == true;
    } catch (_) {
      return false;
    }
  }
}

Stream<String> geminiChat(http.Client client, YumeEndpoint endpoint,
    Map<String, dynamic> body) async* {
  final req = http.Request('POST', endpoint.uri)
    ..headers.addAll(endpoint.headers)
    ..bodyBytes = utf8.encode(jsonEncode(body));
  final response = await client.send(req).timeout(const Duration(seconds: 25));
  if (response.statusCode != 200) {
    await response.stream.listen(null).cancel();
    throw ChatFailure(switch (response.statusCode) {
      400 || 401 || 403 => 'YumeAI could not connect to online chat.',
      429 => 'Online chat quota reached. Try again later.',
      _ => 'Online chat is unavailable. Try again later.'
    });
  }
  var sent = false;
  await for (final line in response.stream
      .timeout(const Duration(seconds: 30))
      .transform(utf8.decoder)
      .transform(const LineSplitter())) {
    if (!line.startsWith('data:')) continue;
    final data = line.substring(5).trim();
    if (data.isEmpty || data == '[DONE]') continue;
    final event = jsonDecode(data);
    if (event['error'] != null)
      throw const ChatFailure(
          'The server interrupted this response. Please retry.');
    final candidate = (event['candidates'] as List?)?.firstOrNull;
    for (final part in candidate?['content']?['parts'] ?? []) {
      if (part['thought'] == true || part['text'] is! String) continue;
      final text = part['text'] as String;
      if (text.isNotEmpty) {
        sent = true;
        yield text;
      }
    }
    if (candidate?['finishReason'] == 'MAX_TOKENS')
      yield '\n\nAsk me to continue for more detail.';
  }
  if (!sent)
    throw const ChatFailure(
        'No answer returned. Try rephrasing your question.');
}
