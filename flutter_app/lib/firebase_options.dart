// Firebase project: pranvaidya-86e78 (PranVaidya).
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
    appId: '1:379526029905:web:1a7d52c8b186a216044e70',
    messagingSenderId: '379526029905',
    projectId: 'pranvaidya-86e78',
    authDomain: 'pranvaidya-86e78.firebaseapp.com',
    storageBucket: 'pranvaidya-86e78.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
    appId: '1:379526029905:android:bac606e29c261199044e70',
    messagingSenderId: '379526029905',
    projectId: 'pranvaidya-86e78',
    authDomain: 'pranvaidya-86e78.firebaseapp.com',
    storageBucket: 'pranvaidya-86e78.firebasestorage.app',
  );
}
