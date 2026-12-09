import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import 'onboarding_screen.dart';
import 'auth_screen.dart';
import 'home_screen.dart';
import '../services/auth_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..forward();

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _go();
    }
  }

  Future<void> _go() async {
    final prefs = await SharedPreferences.getInstance();
    // Warm every artwork so later screens paint instantly (important on web).
    final warm = Future.wait([
      for (final a in const [
        'assets/images/onb_herbs.jpg',
        'assets/images/onb_shield.jpg',
        'assets/images/hero_wide.jpg',
        'assets/images/splash_portrait.jpg',
        'assets/images/pv_mark.png',
        'assets/images/logo_full.png',
        'assets/images/onb_triveni.jpg',
      ])
        precacheImage(AssetImage(a), context).catchError((_) {}),
    ]).timeout(const Duration(seconds: 12), onTimeout: () => []);
    await Future.wait([warm, Future.delayed(const Duration(milliseconds: 2300))]);
    if (!mounted) return;
    final seen = prefs.getBool('pv_onboarded') ?? false;
    final signed = await AuthService.isSignedIn();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 700),
      pageBuilder: (_, __, ___) => !seen ? const OnboardingScreen() : (signed ? const HomeScreen() : const AuthScreen()),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final wide = size.width > size.height;
    return Scaffold(
      backgroundColor: PV.cream,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Portrait artwork on phones, wide artwork on desktop / tablets in landscape.
          if (!wide)
            Image.asset('assets/images/splash_portrait.jpg', fit: BoxFit.cover)
          else
            Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.2),
                  radius: 1.1,
                  colors: [Colors.white, PV.cream, Color(0xFFE3EEDB)],
                  stops: [0, 0.5, 1],
                ),
              ),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ScaleTransition(
                    scale: Tween(begin: 0.92, end: 1.0)
                        .animate(CurvedAnimation(parent: _c, curve: const Interval(0, 0.6, curve: Curves.easeOutBack))),
                    child: Image.asset('assets/images/logo_full.png',
                        width: (size.width * 0.42).clamp(280.0, 620.0)),
                  ),
                  const SizedBox(height: 28),
                  _tagline(context),
                ]),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 48,
            child: FadeTransition(
              opacity: CurvedAnimation(parent: _c, curve: const Interval(0.4, 1)),
              child: Column(
                children: [
                  if (!wide) _tagline(context),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: 140,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (_, __) => LinearProgressIndicator(
                          value: _c.value,
                          minHeight: 4,
                          backgroundColor: Colors.white.withOpacity(0.5),
                          valueColor: const AlwaysStoppedAnimation(PV.gold),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tagline(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.78),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: PV.gold.withOpacity(0.6)),
        ),
        child: const Text(
          'Ayurveda  •  Unani  •  TCM  •  Home Remedies',
          style: TextStyle(color: PV.teal, fontWeight: FontWeight.w700, letterSpacing: 0.4),
        ),
      );
}
