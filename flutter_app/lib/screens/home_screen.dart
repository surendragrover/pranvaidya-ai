import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';
import '../main.dart';
import '../services/vaidya_api.dart';
import '../theme.dart';
import '../services/auth_service.dart';
import '../widgets/legal.dart';
import 'auth_screen.dart';

class Tradition {
  final String key, labelKey, emoji, hintText;
  const Tradition(this.key, this.labelKey, this.emoji, this.hintText);
  String get label => tr(labelKey);
  String get hint => hintText.startsWith('@') ? tr(hintText.substring(1)) : hintText;
}

const traditions = [
  Tradition('Holistic Vaidya (Ayurveda + TCM + Unani)', 't_holistic', '🌿', 'Ayurveda + TCM + Unani'),
  Tradition('Classical Ayurveda', 't_ayurveda', '🪷', 'Charaka • Sushruta'),
  Tradition('Pure Traditional Chinese Medicine (TCM)', 't_tcm', '☯️', 'Qi • Yin-Yang'),
  Tradition('Unani Tibb', 't_unani', '🌙', 'Ibn Sina • Mizaj'),
  Tradition('Traditional Home Remedies', 't_home', '🏡', '@h_home'),
];

const prakritis = ['Unknown', 'Vata', 'Pitta', 'Kapha', 'Vata-Pitta', 'Pitta-Kapha', 'Vata-Kapha', 'Tridoshic'];

const quickAsks = [
  ['🔥', 'q1'],
  ['🩸', 'q2'],
  ['🤧', 'q3'],
  ['😴', 'q4'],
  ['🦵', 'q5'],
  ['🌬️', 'q6'],
];

/// Client-side red-flag check: shown at once, before the engine answers.
const _redFlags = [
  'chest pain', 'heart attack', 'stroke', 'paralysis', 'suicid', 'kill myself', 'unconscious',
  'सीने में दर्द', 'छाती में दर्द', 'हार्ट अटैक', 'लकवा', 'आत्महत्या', 'बेहोश',
  'seene mein dard', 'chhati mein dard', 'lakwa', 'behosh',
  'سینے میں درد', 'ألم في الصدر', '胸痛', 'dolor de pecho', 'douleur thoracique', 'dor no peito',
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();

  String get _lang => appLang.value;
  String _tradition = traditions.first.key;
  String _prakriti = 'Unknown';
  bool _loading = false;
  List<Map<String, String>> _msgs = [];
  String _uid = '', _uName = '', _uEmail = '', _uPhone = '';
  bool _guest = true;

  // Each signed-in user keeps their own case history on this device.
  String get _histKey => _uid.isEmpty ? 'pv_chat_history' : 'pv_chat_history_$_uid';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    _uid = p.getString('pv_user_uid') ?? '';
    _uName = p.getString('pv_user_name') ?? '';
    _uEmail = p.getString('pv_user_email') ?? '';
    _uPhone = p.getString('pv_user_phone') ?? '';
    _guest = p.getBool('pv_guest') ?? true;
    final raw = p.getString(_histKey);
    setState(() {
      _tradition = p.getString('pv_tradition') ?? _tradition;
      _prakriti = p.getString('pv_prakriti') ?? _prakriti;
      if (raw != null) {
        _msgs = (jsonDecode(raw) as List).map((e) => Map<String, String>.from(e)).toList();
      }
    });
    _scrollDown();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_histKey, jsonEncode(_msgs));
    await p.setString('pv_tradition', _tradition);
    await p.setString('pv_prakriti', _prakriti);
  }

  bool _isRtl(String text, String lang) =>
      lang == 'Urdu' || lang == 'Arabic' || RegExp(r'^[^A-Za-z\u0900-\u097F]*[\u0600-\u06FF]').hasMatch(text);

  bool _isRedFlag(String q) {
    final s = q.toLowerCase();
    return _redFlags.any((f) => s.contains(f));
  }

  List<Map<String, String>> _historyForEngine() {
    final out = <Map<String, String>>[];
    for (final m in _msgs) {
      if (m['ok'] == 'false' || m['role'] == 'alert') continue;
      final role = m['role'] == 'user' ? 'user' : 'assistant';
      if (out.isNotEmpty && out.last['role'] == role) out.removeLast();
      out.add({'role': role, 'content': m['content'] ?? ''});
    }
    while (out.isNotEmpty && out.first['role'] != 'user') {
      out.removeAt(0);
    }
    if (out.isNotEmpty && out.last['role'] == 'user') out.removeLast();
    return out;
  }

  Future<void> _send([String? preset]) async {
    final q = (preset ?? _ctrl.text).trim();
    if (q.isEmpty || _loading) return;
    final history = _historyForEngine();
    setState(() {
      _msgs.add({'role': 'user', 'content': q, 'lang': _lang});
      if (_isRedFlag(q)) {
        _msgs.add({
          'role': 'alert',
          'content': tr('emergency'),
          'lang': _lang,
        });
      }
      _loading = true;
      _ctrl.clear();
    });
    _scrollDown();

    final r = await VaidyaApi.consult(
      message: q,
      language: _lang,
      tradition: _tradition,
      prakriti: _prakriti,
      history: history,
    );
    if (!mounted) return;
    setState(() {
      _msgs.add({'role': 'assistant', 'content': r.text, 'lang': r.lang, 'ok': r.ok ? 'true' : 'false', 'q': q});
      _loading = false;
    });
    await _save();
    _scrollDown();
  }

  void _scrollDown() {
    Future.delayed(const Duration(milliseconds: 250), () {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
      }
    });
  }

  Future<void> _clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_histKey);
    setState(() => _msgs.clear());
  }

  Future<void> _signOut() async {
    await AuthService.signOut();
    final p = await SharedPreferences.getInstance();
    for (final k in ['pv_user_uid', 'pv_user_name', 'pv_user_email', 'pv_user_phone']) {
      await p.remove(k);
    }
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) => const AuthScreen(),
        transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
      ),
      (_) => false,
    );
  }

  Widget _profileCard({bool light = false}) {
    final signed = !_guest && _uid.isNotEmpty;
    final title = signed ? (_uName.isNotEmpty ? _uName : (_uEmail.isNotEmpty ? _uEmail : (_uPhone.isNotEmpty ? _uPhone : tr('signedInUser')))) : tr('guestUser');
    final sub = signed ? [if (_uName.isNotEmpty && _uEmail.isNotEmpty) _uEmail, if (_uPhone.isNotEmpty && _uPhone != title) _uPhone].join('  ·  ') : tr('guestNote');
    final fg = light ? Colors.white : PV.ink;
    final initial = title.isNotEmpty ? title.characters.first.toUpperCase() : '?';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: light ? Colors.white.withOpacity(0.10) : PV.teal.withOpacity(0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: PV.gold.withOpacity(light ? 0.55 : 0.45)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: PV.gold,
            child: signed
                ? Text(initial, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18))
                : const Icon(Icons.person_outline, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: fg)),
              if (sub.isNotEmpty)
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, height: 1.35, color: fg.withOpacity(0.85))),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: light ? PV.goldLight : PV.teal, padding: EdgeInsets.zero),
            onPressed: _signOut,
            icon: Icon(signed ? Icons.logout : Icons.login, size: 18),
            label: Text(signed ? tr('signOut') : tr('signInBtn'), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          const Spacer(),
          LegalLinks(color: light ? Colors.white : PV.teal),
        ]),
      ]),
    );
  }

  // ───────────────────────────── UI ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final wide = w >= 1000;
    return Scaffold(
      body: wide
          ? Row(children: [
              SizedBox(width: 340, child: _sidebar(context)),
              Expanded(child: _chatArea(context, wide: true)),
            ])
          : _chatArea(context, wide: false),
    );
  }

  Widget _sidebar(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: PV.royal),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            _brand(light: true),
            const SizedBox(height: 20),
            _profileCard(light: true),
            const SizedBox(height: 22),
            _sectionTitle(tr('tradition'), light: true),
            const SizedBox(height: 10),
            ...traditions.map((t) => _traditionTile(t)),
            const SizedBox(height: 20),
            _sectionTitle(tr('language'), light: true),
            const SizedBox(height: 10),
            _languageWrap(light: true),
            const SizedBox(height: 20),
            _sectionTitle(tr('prakriti'), light: true),
            const SizedBox(height: 10),
            _prakritiWrap(light: true),
            const SizedBox(height: 26),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: PV.gold.withOpacity(0.7)),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _clear,
                  icon: const Icon(Icons.add_comment_outlined, size: 18),
                  label: Text(tr('newConsult')),
                ),
              ),
              const SizedBox(width: 8),
              _themeButton(light: true),
            ]),
            const SizedBox(height: 22),
            _disclaimer(light: true),
          ],
        ),
      ),
    );
  }

  Widget _brand({bool light = false}) => Row(children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: PV.gold, width: 1.4),
          ),
          child: Image.asset('assets/images/pv_mark.png', width: 38, height: 30, fit: BoxFit.contain),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('PranVaidya',
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, color: light ? Colors.white : PV.teal)),
            Text(tr('tagline'),
                style: TextStyle(
                    fontSize: 12.5,
                    letterSpacing: 1.2,
                    color: light ? PV.goldLight : PV.gold,
                    fontWeight: FontWeight.w600)),
          ]),
        ),
      ]);

  Widget _sectionTitle(String t, {bool light = false}) => Text(t.toUpperCase(),
      style: TextStyle(
          letterSpacing: 1.6,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: light ? PV.goldLight : PV.gold));

  Widget _traditionTile(Tradition t) {
    final sel = t.key == _tradition;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          setState(() => _tradition = t.key);
          _save();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: sel ? Colors.white : Colors.white.withOpacity(0.07),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: sel ? PV.gold : Colors.white24),
          ),
          child: Row(children: [
            Text(t.emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.label,
                    style: TextStyle(fontWeight: FontWeight.w700, color: sel ? PV.teal : Colors.white)),
                Text(t.hint, style: TextStyle(fontSize: 12, color: sel ? PV.ink.withOpacity(0.6) : Colors.white60)),
              ]),
            ),
            if (sel) const Icon(Icons.check_circle, color: PV.gold, size: 20),
          ]),
        ),
      ),
    );
  }

  Widget _pill(String label, bool sel, VoidCallback onTap, {bool light = false}) => InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: sel ? PV.gold : (light ? Colors.white.withOpacity(0.08) : Colors.transparent),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: sel ? PV.gold : (light ? Colors.white24 : PV.gold.withOpacity(0.45))),
          ),
          child: Text(label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
                color: sel ? PV.tealDeep : (light ? Colors.white : Theme.of(context).colorScheme.onSurface),
              )),
        ),
      );

  Widget _languageWrap({bool light = false}) => Wrap(
        spacing: 7,
        runSpacing: 7,
        children: languages.entries
            .map((e) => _pill(e.value, e.key == _lang, () {
                  setLang(e.key).then((_) => setState(() {}));
                }, light: light))
            .toList(),
      );

  Widget _prakritiWrap({bool light = false}) => Wrap(
        spacing: 7,
        runSpacing: 7,
        children: prakritis
            .map((p) => _pill(p == 'Unknown' ? tr('unknown') : p, p == _prakriti, () {
                  setState(() => _prakriti = p);
                  _save();
                }, light: light))
            .toList(),
      );

  Widget _themeButton({bool light = false}) {
    final dark = PranVaidyaApp.of(context).mode == ThemeMode.dark;
    return IconButton.filledTonal(
      style: IconButton.styleFrom(backgroundColor: light ? Colors.white12 : PV.gold.withOpacity(0.15)),
      tooltip: dark ? tr('light') : tr('dark'),
      onPressed: () => PranVaidyaApp.of(context).toggleTheme().then((_) => setState(() {})),
      icon: Icon(dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          color: light ? PV.goldLight : PV.teal),
    );
  }

  Widget _disclaimer({bool light = false}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: light ? Colors.black.withOpacity(0.18) : PV.gold.withOpacity(0.10),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          tr('disclaimer'),
          style: TextStyle(fontSize: 12, height: 1.5, color: light ? Colors.white70 : PV.ink.withOpacity(0.7)),
        ),
      );

  void _openSettings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void refresh(VoidCallback f) {
            setState(f);
            setSheet(() {});
            _save();
          }

          Widget pills(List<MapEntry<String, String>> items, String cur, void Function(String) set) => Wrap(
                spacing: 7,
                runSpacing: 7,
                children: items.map((e) => _pill(e.value, e.key == cur, () => refresh(() => set(e.key)))).toList(),
              );

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _sectionTitle(tr('profile')),
                const SizedBox(height: 10),
                _profileCard(),
                const SizedBox(height: 20),
                _sectionTitle(tr('tradition')),
                const SizedBox(height: 10),
                pills(traditions.map((t) => MapEntry(t.key, '${t.emoji} ${t.label}')).toList(), _tradition,
                    (v) => _tradition = v),
                const SizedBox(height: 20),
                _sectionTitle(tr('language')),
                const SizedBox(height: 10),
                pills(languages.entries.toList(), _lang, (v) => setLang(v)),
                const SizedBox(height: 20),
                _sectionTitle(tr('prakriti')),
                const SizedBox(height: 10),
                pills(prakritis.map((p) => MapEntry(p, p == 'Unknown' ? tr('unknown') : p)).toList(), _prakriti,
                    (v) => _prakriti = v),
                const SizedBox(height: 20),
                _disclaimer(),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _mobileHeader() {
    final t = traditions.firstWhere((e) => e.key == _tradition, orElse: () => traditions.first);
    return Container(
      decoration: const BoxDecoration(
        gradient: PV.royal,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 8, 16),
          child: Column(children: [
            Row(children: [
              Expanded(child: _brand(light: true)),
              _themeButton(light: true),
              IconButton(
                tooltip: tr('newConsult'),
                onPressed: _clear,
                icon: const Icon(Icons.add_comment_outlined, color: Colors.white),
              ),
            ]),
            const SizedBox(height: 12),
            InkWell(
              onTap: _openSettings,
              borderRadius: BorderRadius.circular(30),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: PV.gold.withOpacity(0.55)),
                ),
                child: Row(children: [
                  Text(t.emoji, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${t.label}  •  ${languages[_lang]}  •  ${_prakriti == 'Unknown' ? '${tr('prakriti')}?' : _prakriti}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Icon(Icons.tune_rounded, color: PV.goldLight, size: 20),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _chatArea(BuildContext context, {required bool wide}) {
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      if (!wide) _mobileHeader(),
      Expanded(
        child: _msgs.isEmpty
            ? _welcome(wide)
            : ListView.builder(
                controller: _scroll,
                padding: EdgeInsets.symmetric(horizontal: wide ? 48 : 14, vertical: 18),
                itemCount: _msgs.length + (_loading ? 1 : 0),
                itemBuilder: (_, i) => i == _msgs.length ? const _ThinkingBubble() : _bubble(_msgs[i], wide),
              ),
      ),
      if (_msgs.isEmpty && _loading) const _ThinkingBubble(),
      _composer(scheme, wide),
    ]);
  }

  Widget _welcome(bool wide) {
    return LayoutBuilder(builder: (ctx, c) {
      return SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: wide ? 48 : 18, vertical: 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight - 40),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: AspectRatio(
                  aspectRatio: 1120 / 614,
                  child: Image.asset('assets/images/hero_wide.jpg', fit: BoxFit.cover),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(tr('hello'), style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(
              tr('helloSub'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15.5, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.9)),
            ),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: quickAsks
                  .map((q) => ActionChip(
                        label: Text('${q[0]} ${tr(q[1])}'),
                        backgroundColor: Theme.of(context).cardTheme.color,
                        onPressed: () => _send(tr(q[1])),
                      ))
                  .toList(),
            ),
          ]),
        ),
      );
    });
  }

  Widget _bubble(Map<String, String> m, bool wide) {
    final role = m['role'];
    final txt = m['content'] ?? '';
    final rtl = _isRtl(txt, m['lang'] ?? 'English');
    final dark = Theme.of(context).brightness == Brightness.dark;

    if (role == 'alert') {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: PV.danger.withOpacity(0.10),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: PV.danger.withOpacity(0.6)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.emergency_rounded, color: PV.danger),
          const SizedBox(width: 10),
          Expanded(child: Text(txt, style: const TextStyle(color: PV.danger, fontWeight: FontWeight.w600, height: 1.5))),
        ]),
      );
    }

    final isUser = role == 'user';
    final failed = m['ok'] == 'false';
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: wide ? 760 : MediaQuery.of(context).size.width * 0.86),
      margin: const EdgeInsets.symmetric(vertical: 7),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        gradient: isUser ? PV.royal : null,
        color: isUser ? null : (dark ? const Color(0xFF142926) : Colors.white),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
          bottomLeft: Radius.circular(isUser ? 20 : 4),
          bottomRight: Radius.circular(isUser ? 4 : 20),
        ),
        border: isUser ? null : Border.all(color: PV.gold.withOpacity(0.35)),
        boxShadow: [BoxShadow(color: PV.teal.withOpacity(0.08), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: isUser
            ? SelectableText(txt, style: const TextStyle(color: Colors.white, fontSize: 15.5, height: 1.45))
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset('assets/images/pv_mark.png', width: 22, height: 16),
                  const SizedBox(width: 6),
                  const Text('PranVaidya', style: TextStyle(color: PV.gold, fontWeight: FontWeight.w800, fontSize: 12.5)),
                ]),
                const SizedBox(height: 6),
                MarkdownBody(
                  data: txt,
                  selectable: true,
                  styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
                    p: TextStyle(fontSize: 15.5, height: 1.6, color: dark ? const Color(0xFFF1F5EF) : const Color(0xFF111A14), fontWeight: FontWeight.w500),
                    listBulletPadding: const EdgeInsets.only(right: 6),
                    em: TextStyle(fontStyle: FontStyle.italic, color: dark ? const Color(0xFFF1F5EF) : const Color(0xFF111A14)),
                    blockquote: TextStyle(fontSize: 15, height: 1.55, color: dark ? const Color(0xFFF1F5EF) : const Color(0xFF111A14)),
                    tableBody: TextStyle(color: dark ? const Color(0xFFF1F5EF) : const Color(0xFF111A14)),
                    h1: const TextStyle(color: PV.emerald, fontWeight: FontWeight.w800, fontSize: 19),
                    h2: const TextStyle(color: PV.emerald, fontWeight: FontWeight.w800, fontSize: 17.5),
                    h3: const TextStyle(color: PV.emerald, fontWeight: FontWeight.w700, fontSize: 16),
                    strong: TextStyle(fontWeight: FontWeight.w800, color: dark ? PV.goldLight : PV.teal),
                    listBullet: const TextStyle(color: PV.gold),
                    blockquoteDecoration: BoxDecoration(
                      color: PV.gold.withOpacity(0.10),
                      border: const Border(left: BorderSide(color: PV.gold, width: 3)),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    tooltip: tr('copy'),
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: txt));
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(tr('copied')), duration: const Duration(seconds: 1)));
                    },
                    icon: const Icon(Icons.copy_rounded, color: PV.gold),
                  ),
                  if (failed && m['q'] != null)
                    TextButton.icon(
                      onPressed: _loading
                          ? null
                          : () {
                              setState(() => _msgs.remove(m));
                              final q = m['q']!;
                              if (_msgs.isNotEmpty && _msgs.last['content'] == q) _msgs.removeLast();
                              _send(q);
                            },
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(tr('retry')),
                    ),
                ]),
              ]),
      ),
    );
    return Align(alignment: isUser ? Alignment.centerRight : Alignment.centerLeft, child: bubble);
  }

  Widget _composer(ColorScheme scheme, bool wide) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(wide ? 48 : 12, 8, wide ? 48 : 12, 12),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _ctrl,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              style: TextStyle(fontSize: 15.5, color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFF1F5EF) : const Color(0xFF111A14)),
              decoration: InputDecoration(
                hintText: tr('hint'),
                prefixIcon: const Icon(Icons.spa_rounded, color: PV.gold),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            decoration: BoxDecoration(
              gradient: PV.royal,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: PV.teal.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 4))],
            ),
            child: IconButton(
              iconSize: 24,
              padding: const EdgeInsets.all(14),
              onPressed: _loading ? null : () => _send(),
              icon: _loading
                  ? const SizedBox(
                      width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: PV.goldLight))
                  : const Icon(Icons.send_rounded, color: Colors.white),
            ),
          ),
        ]),
      ),
    );
  }
}

class _ThinkingBubble extends StatefulWidget {
  const _ThinkingBubble();

  @override
  State<_ThinkingBubble> createState() => _ThinkingBubbleState();
}

class _ThinkingBubbleState extends State<_ThinkingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: PV.gold.withOpacity(0.35)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          RotationTransition(turns: _c, child: const Text('🌿', style: TextStyle(fontSize: 18))),
          const SizedBox(width: 10),
          Flexible(
            child: Text(tr('thinking'),
                style: const TextStyle(fontWeight: FontWeight.w600, color: PV.emerald)),
          ),
        ]),
      ),
    );
  }
}
