import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

/// Google sign-in for desktop (Windows, macOS, Linux).
/// Opens pranvaidya.com/web/desktop-login.html in the system browser, which
/// signs in with Firebase (Google) and hands the Google ID token back to this
/// app on a local loopback port. The app then signs in to Firebase with the
/// Identity Toolkit REST API, which also verifies the token.
class DesktopGoogle {
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY', defaultValue: 'AIzaSyCg1SDyVXg2kJBZ3OGAlgRW6mJXKy3WBro');
  static const _loginPage = 'https://pranvaidya.com/web/desktop-login.html';

  static String _rand(int n) {
    const c = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final r = Random.secure();
    return List.generate(n, (_) => c[r.nextInt(c.length)]).join();
  }

  static Future<void> _open(String url) async {
    const mode = ProcessStartMode.detached;
    if (Platform.isWindows) {
      await Process.start('rundll32', ['url.dll,FileProtocolHandler', url], mode: mode);
    } else if (Platform.isMacOS) {
      await Process.start('open', [url], mode: mode);
    } else {
      await Process.start('xdg-open', [url], mode: mode);
    }
  }

  static String _page(String text) =>
      '<!doctype html><html><head><meta charset="utf-8"><title>PranVaidya</title></head>'
      '<body style="font-family:Segoe UI,Arial;background:#F8F7EE;text-align:center;padding-top:90px">'
      '<h2 style="color:#0B5E3C">PranVaidya</h2><p style="color:#111A14;font-size:18px">$text</p></body></html>';

  /// Returns {uid, email, name}. Throws on failure, cancel or timeout.
  static Future<Map<String, String>> signIn() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    try {
      final state = _rand(32);
      await _open('$_loginPage?port=${server.port}&state=$state');

      String? gid;
      await for (final req in server.timeout(const Duration(minutes: 5))) {
        final q = req.uri.queryParameters;
        if (req.uri.path != '/cb') {
          req.response.statusCode = 404;
          await req.response.close();
          continue;
        }
        final ok = q['state'] == state && (q['gid'] ?? '').isNotEmpty;
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write(_page(ok
              ? 'Sign-in complete. You can close this tab and return to the app.'
              : 'Sign-in did not complete. Please try again from the app.'));
        await req.response.close();
        if (ok) gid = q['gid'];
        break;
      }
      if (gid == null) throw Exception('cancelled');

      final fb = await http.post(
        Uri.parse('https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=$_apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'postBody': 'id_token=$gid&providerId=google.com',
          'requestUri': 'https://pranvaidya.com',
          'returnSecureToken': true,
          'returnIdpCredential': true,
        }),
      );
      final fj = jsonDecode(fb.body) as Map<String, dynamic>;
      if (fb.statusCode != 200) throw Exception('firebase');
      return {
        'uid': (fj['localId'] ?? '').toString(),
        'email': (fj['email'] ?? '').toString(),
        'name': (fj['displayName'] ?? fj['fullName'] ?? '').toString(),
      };
    } finally {
      await server.close(force: true);
    }
  }
}
