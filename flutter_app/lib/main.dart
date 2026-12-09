import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n.dart';
import 'theme.dart';
import 'screens/splash_screen.dart';
import 'services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadLang();
  await AuthService.init();
  runApp(const PranVaidyaApp());
}

class PranVaidyaApp extends StatefulWidget {
  const PranVaidyaApp({super.key});

  static _PranVaidyaAppState of(BuildContext context) =>
      context.findAncestorStateOfType<_PranVaidyaAppState>()!;

  @override
  State<PranVaidyaApp> createState() => _PranVaidyaAppState();
}

class _PranVaidyaAppState extends State<PranVaidyaApp> {
  ThemeMode _mode = ThemeMode.light;
  ThemeMode get mode => _mode;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (p.getBool('pv_dark') == true) setState(() => _mode = ThemeMode.dark);
    });
  }

  Future<void> toggleTheme() async {
    final p = await SharedPreferences.getInstance();
    setState(() => _mode = _mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
    await p.setBool('pv_dark', _mode == ThemeMode.dark);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLang,
      builder: (context, lang, _) => MaterialApp(
      title: 'PranVaidya AI',
      builder: (context, child) => Directionality(
        textDirection: isRtlLang ? TextDirection.rtl : TextDirection.ltr,
        child: child!,
      ),
      debugShowCheckedModeBanner: false,
      theme: PV.light(),
      darkTheme: PV.dark(),
      themeMode: _mode,
      home: const SplashScreen(),
    ),
    );
  }
}
