import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import 'kb_service.dart';

class VaidyaReply {
  final String text;
  final String lang;
  final bool ok;
  const VaidyaReply(this.text, this.lang, {this.ok = true});
}

/// Talks to the PranVaidya engine.
/// Native apps (Android, iOS, Windows, macOS, Linux) call the Modal endpoint directly.
/// The web build calls pranvaidya.com/web/api.php, which forwards to the same engine
/// (avoids browser CORS limits).
class VaidyaApi {
  static const String modalUrl =
      'https://surendragrover--pranavaidya-gpu-server-pranavaidyagpu-consult.us-east.modal.run';
  static const String webProxyUrl = 'https://pranvaidya.com/web/api.php';

  static Uri get _primary => Uri.parse(kIsWeb ? webProxyUrl : modalUrl);
  static Uri get _secondary => Uri.parse(kIsWeb ? modalUrl : webProxyUrl);

  static Future<VaidyaReply> consult({
    required String message,
    required String language,
    required String tradition,
    required String prakriti,
    List<Map<String, String>> history = const [],
  }) async {
    // Classical Knowledge Base first: reviewed answers for common conditions, instant and offline.
    final kb = await KbService.answer(message, language: language);
    if (kb != null) return VaidyaReply(kb, language);

    final body = jsonEncode({
      'message': message,
      'language': language,
      'tradition': tradition,
      'prakriti': prakriti,
      'max_tokens': 550,
      'history': history.length > 4 ? history.sublist(history.length - 4) : history,
    });

    for (final uri in [_primary, _primary, _secondary]) {
      try {
        final res = await http
            .post(uri, headers: {'Content-Type': 'application/json'}, body: body)
            .timeout(const Duration(seconds: 160));
        if (res.statusCode == 200) {
          final data = jsonDecode(utf8.decode(res.bodyBytes));
          final reply = (data['reply'] ?? '').toString().trim();
          if (reply.isNotEmpty) {
            return VaidyaReply(reply, (data['detected_language'] ?? language).toString());
          }
        }
      } catch (_) {
        // try the next route
      }
    }
    return const VaidyaReply(
      'PranVaidya could not answer right now. Please send again.',
      'English',
      ok: false,
    );
  }
}
