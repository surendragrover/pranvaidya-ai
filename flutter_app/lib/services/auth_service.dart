import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_options.dart';

/// Firebase sign-in (Google + phone OTP) runs on Android, iOS and Web.
/// Desktop builds (Windows, macOS, Linux) skip it and continue as guest.
class AuthService {
  static bool _ready = false;

  static bool get supported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  static bool get ready => _ready;

  static Future<void> init() async {
    if (!supported) return;
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  static Future<bool> isSignedIn() async {
    final p = await SharedPreferences.getInstance();
    // Guests (skipped sign-in) see the sign-in screen again on next launch.
    if (p.getBool('pv_signed') == true && p.getBool('pv_guest') != true) return true;
    return _ready && FirebaseAuth.instance.currentUser != null;
  }

  static Future<void> signOut() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('pv_signed');
    await p.remove('pv_guest');
    if (_ready) await FirebaseAuth.instance.signOut();
  }
}
