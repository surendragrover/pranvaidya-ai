import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';
import '../services/auth_service.dart';
import '../services/desktop_google_stub.dart'
    if (dart.library.io) '../services/desktop_google_io.dart';
import '../theme.dart';
import '../widgets/legal.dart';
import 'home_screen.dart';

/// Sign up / sign in: Google or mobile number with OTP.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  String _cc = '+91';
  bool _busy = false;
  bool _otpSent = false;
  String? _error;

  // Android flow
  String? _verificationId;
  int? _resendToken;
  // Web flow
  ConfirmationResult? _webConfirm;

  static const _codes = ['+91', '+1', '+44', '+971', '+966', '+92', '+880', '+977', '+94', '+86', '+61', '+65', '+49', '+33', '+34', '+55'];

  Future<void> _done({bool guest = false, Map<String, String>? desktopUser}) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('pv_signed', true);
    await p.setBool('pv_guest', guest);
    if (guest) {
      for (final k in ['pv_user_uid', 'pv_user_name', 'pv_user_email', 'pv_user_phone']) {
        await p.remove(k);
      }
    }
    if (desktopUser != null) {
      await p.remove('pv_user_phone');
      await p.setString('pv_user_name', desktopUser['name'] ?? '');
      await p.setString('pv_user_email', desktopUser['email'] ?? '');
      await p.setString('pv_user_uid', desktopUser['uid'] ?? '');
    }
    final u = AuthService.ready ? FirebaseAuth.instance.currentUser : null;
    if (!guest && u != null) {
      await p.setString('pv_user_name', u.displayName ?? '');
      await p.setString('pv_user_phone', u.phoneNumber ?? '');
      await p.setString('pv_user_email', u.email ?? '');
      await p.setString('pv_user_uid', u.uid);
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 600),
      pageBuilder: (_, __, ___) => const HomeScreen(),
      transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
    ));
  }

  void _fail(Object e) {
    var msg = tr('authError');
    if (e is FirebaseAuthException) {
      msg = '${tr('authError')} (${e.code})';
      switch (e.code) {
        case 'invalid-phone-number':
          msg = tr('badPhone');
          break;
        case 'invalid-verification-code':
        case 'session-expired':
          msg = tr('badOtp');
          break;
        case 'too-many-requests':
        case 'quota-exceeded':
          msg = tr('tooMany');
          break;
        case 'popup-closed-by-user':
        case 'web-context-canceled':
        case 'canceled':
          msg = '';
          break;
      }
    }
    if (mounted) setState(() {
      _busy = false;
      _error = msg.isEmpty ? null : msg;
    });
  }

  Future<void> _google() async {
    setState(() { _busy = true; _error = null; });
    if (!AuthService.supported) {
      try {
        final u = await DesktopGoogle.signIn();
        await _done(desktopUser: u);
      } catch (e) {
        _fail(e);
      }
      return;
    }
    try {
      final provider = GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'});
      if (kIsWeb) {
        await FirebaseAuth.instance.signInWithPopup(provider);
      } else {
        await FirebaseAuth.instance.signInWithProvider(provider);
      }
      await _done();
    } catch (e) {
      _fail(e);
    }
  }

  String get _fullPhone {
    final digits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    return '$_cc$digits';
  }

  Future<void> _sendOtp() async {
    final digits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 6) {
      setState(() => _error = tr('badPhone'));
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      if (kIsWeb) {
        _webConfirm = await FirebaseAuth.instance.signInWithPhoneNumber(_fullPhone);
        setState(() { _otpSent = true; _busy = false; });
      } else {
        await FirebaseAuth.instance.verifyPhoneNumber(
          phoneNumber: _fullPhone,
          forceResendingToken: _resendToken,
          timeout: const Duration(seconds: 60),
          verificationCompleted: (cred) async {
            // Android can read the SMS by itself.
            try {
              await FirebaseAuth.instance.signInWithCredential(cred);
              await _done();
            } catch (e) {
              _fail(e);
            }
          },
          verificationFailed: _fail,
          codeSent: (id, token) {
            if (!mounted) return;
            setState(() {
              _verificationId = id;
              _resendToken = token;
              _otpSent = true;
              _busy = false;
            });
          },
          codeAutoRetrievalTimeout: (id) => _verificationId = id,
        );
      }
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _verify() async {
    final code = _otp.text.trim();
    if (code.length < 6) {
      setState(() => _error = tr('badOtp'));
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      if (kIsWeb) {
        await _webConfirm!.confirm(code);
      } else {
        final cred = PhoneAuthProvider.credential(verificationId: _verificationId!, smsCode: code);
        await FirebaseAuth.instance.signInWithCredential(cred);
      }
      await _done();
    } catch (e) {
      _fail(e);
    }
  }

  @override
  void dispose() {
    _phone.dispose();
    _otp.dispose();
    super.dispose();
  }

  Widget _card(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? const Color(0xFFF1F5EF) : const Color(0xFF111A14);
    final supported = AuthService.supported;
    return Container(
      constraints: const BoxConstraints(maxWidth: 440),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF142926) : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: PV.gold.withOpacity(0.45)),
        boxShadow: [BoxShadow(color: PV.teal.withOpacity(0.12), blurRadius: 30, offset: const Offset(0, 10))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Image.asset('assets/images/pv_mark.png', height: 64),
        const SizedBox(height: 12),
        Text(tr('authTitle'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: dark ? PV.goldLight : PV.teal)),
        const SizedBox(height: 6),
        Text(tr('authSub'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.45, color: ink.withOpacity(0.8))),
        const SizedBox(height: 22),
        ...[
          OutlinedButton(
            onPressed: _busy ? null : _google,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: Colors.white,
              side: BorderSide(color: Colors.black.withOpacity(0.15)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text('G', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF4285F4))),
              const SizedBox(width: 12),
              Text(tr('withGoogle'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Color(0xFF1F1F1F))),
            ]),
          ),
          if (!supported) ...[
            const SizedBox(height: 14),
            Text(tr('authDesktop'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.5, color: ink.withOpacity(0.75))),
          ],
          if (supported) ...[
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: Divider(color: PV.gold.withOpacity(0.5))),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(tr('or'), style: TextStyle(color: ink.withOpacity(0.7)))),
            Expanded(child: Divider(color: PV.gold.withOpacity(0.5))),
          ]),
          const SizedBox(height: 18),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(children: [
              Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PV.gold.withOpacity(0.6)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _cc,
                    style: TextStyle(color: ink, fontSize: 15.5, fontWeight: FontWeight.w600),
                    dropdownColor: dark ? const Color(0xFF142926) : Colors.white,
                    items: _codes.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: _otpSent || _busy ? null : (v) => setState(() => _cc = v!),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _phone,
                  enabled: !_otpSent && !_busy,
                  keyboardType: TextInputType.phone,
                  style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(hintText: tr('mobile'), prefixIcon: const Icon(Icons.phone_iphone_rounded, color: PV.gold)),
                  onSubmitted: (_) => _sendOtp(),
                ),
              ),
            ]),
          ),
          if (_otpSent) ...[
            const SizedBox(height: 14),
            Text('${tr('otpSentTo')} $_fullPhone', style: TextStyle(fontSize: 13.5, color: ink.withOpacity(0.8))),
            const SizedBox(height: 8),
            TextField(
              controller: _otp,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: TextStyle(color: ink, fontSize: 22, letterSpacing: 10, fontWeight: FontWeight.w800),
              decoration: InputDecoration(counterText: '', hintText: '••••••'),
              onSubmitted: (_) => _verify(),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _busy ? null : (_otpSent ? _verify : _sendOtp),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: PV.teal,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : Text(_otpSent ? tr('verifyOtp') : tr('sendOtp'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
          ),
          if (_otpSent)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _otpSent = false;
                        _otp.clear();
                        _error = null;
                      }),
              child: Text(tr('changeNumber'), style: const TextStyle(color: PV.teal, fontWeight: FontWeight.w600)),
            ),
          ],
        ],
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: PV.danger, fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy ? null : () => _done(guest: true),
          child: Text(tr('skipSignIn'),
              style: TextStyle(color: ink.withOpacity(0.75), fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 4),
        LegalNotice(color: ink),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: Theme.of(context).brightness == Brightness.dark
              ? null
              : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [PV.cream, Color(0xFFEFF5E9)]),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: _card(context),
            ),
          ),
        ),
      ),
    );
  }
}
