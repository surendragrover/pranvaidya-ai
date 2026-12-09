import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';
import '../theme.dart';
import 'auth_screen.dart';
import 'home_screen.dart';

class _Page {
  final String image, titleKey, bodyKey;
  const _Page(this.image, this.titleKey, this.bodyKey);
}

const _pages = [
  _Page('assets/images/onb_herbs.jpg', 'onb1T', 'onb1B'),
  _Page('assets/images/onb_shield.jpg', 'onb2T', 'onb2B'),
  _Page('assets/images/onb_triveni.jpg', 'onb3T', 'onb3B'),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pc = PageController();
  int _i = 0;

  Future<void> _finish() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('pv_onboarded', true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 600),
      pageBuilder: (_, __, ___) => const AuthScreen(),
      transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
    ));
  }

  Widget _langPicker() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: PV.gold.withOpacity(0.6)),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: appLang.value,
            icon: const Icon(Icons.expand_more_rounded, color: PV.teal),
            borderRadius: BorderRadius.circular(16),
            style: const TextStyle(color: PV.teal, fontWeight: FontWeight.w600, fontSize: 14),
            items: languages.entries
                .map((e) => DropdownMenuItem(
                      value: e.key,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.language_rounded, size: 18, color: PV.gold),
                        const SizedBox(width: 8),
                        Text(e.value),
                      ]),
                    ))
                .toList(),
            onChanged: (v) {
              if (v != null) setLang(v).then((_) => setState(() {}));
            },
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width > 820;
    return Scaffold(
      backgroundColor: PV.cream,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 0),
              child: Row(children: [
                _langPicker(),
                const Spacer(),
                TextButton(onPressed: _finish, child: Text(tr('skip'), style: const TextStyle(color: PV.teal))),
              ]),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pc,
                itemCount: _pages.length,
                onPageChanged: (v) => setState(() => _i = v),
                itemBuilder: (_, i) {
                  final pg = _pages[i];
                  final img = ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: wide ? 520 : 440, maxWidth: wide ? 720 : 560),
                    child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Container(
                      decoration: BoxDecoration(boxShadow: [
                        BoxShadow(color: PV.teal.withOpacity(0.25), blurRadius: 30, offset: const Offset(0, 12)),
                      ]),
                      child: Image.asset(pg.image, fit: BoxFit.contain),
                    ),
                  ),
                  );
                  final text = Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                    children: [
                      Container(height: 3, width: 46, decoration: const BoxDecoration(gradient: PV.goldShine)),
                      const SizedBox(height: 16),
                      Text(tr(pg.titleKey),
                          textAlign: wide ? TextAlign.start : TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: PV.teal, fontSize: 28)),
                      const SizedBox(height: 12),
                      Text(tr(pg.bodyKey),
                          textAlign: wide ? TextAlign.start : TextAlign.center,
                          style: const TextStyle(fontSize: 16, height: 1.55, color: PV.ink)),
                      if (i == _pages.length - 1) ...[
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: wide ? WrapAlignment.start : WrapAlignment.center,
                          children: languages.entries
                              .map((e) => ChoiceChip(
                                    label: Text(e.value),
                                    selected: appLang.value == e.key,
                                    selectedColor: PV.gold,
                                    onSelected: (_) => setLang(e.key).then((_) => setState(() {})),
                                  ))
                              .toList(),
                        ),
                      ],
                    ],
                  );
                  return Padding(
                    padding: EdgeInsets.symmetric(horizontal: wide ? 64 : 28),
                    child: wide
                        ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                            Expanded(flex: 6, child: Center(child: img)),
                            const SizedBox(width: 48),
                            Expanded(flex: 5, child: text),
                          ])
                        : Column(children: [
                            Expanded(child: Center(child: img)),
                            const SizedBox(height: 28),
                            text,
                            const SizedBox(height: 12),
                          ]),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 12, 28, 24),
              child: Row(
                children: [
                  Row(
                    children: List.generate(
                      _pages.length,
                      (k) => AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.only(right: 6),
                        height: 8,
                        width: k == _i ? 26 : 8,
                        decoration: BoxDecoration(
                          color: k == _i ? PV.gold : PV.teal.withOpacity(0.25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () => _i == _pages.length - 1
                        ? _finish()
                        : _pc.nextPage(duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic),
                    icon: Icon(_i == _pages.length - 1 ? Icons.spa : Icons.arrow_forward_rounded),
                    label: Text(_i == _pages.length - 1 ? tr('start') : tr('next')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
