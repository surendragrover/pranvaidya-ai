import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

void main() {
  runApp(const PranVaidyaApp());
}

class PranVaidyaApp extends StatelessWidget {
  const PranVaidyaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PranVaidya AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1B5E20),
          primary: const Color(0xFF1B5E20),
          secondary: const Color(0xFFC59B27),
        ),
        useMaterial3: true,
      ),
      home: const VaidyaHomeScreen(),
    );
  }
}

class VaidyaHomeScreen extends StatefulWidget {
  const VaidyaHomeScreen({super.key});

  @override
  State<VaidyaHomeScreen> createState() => _VaidyaHomeScreenState();
}

class _VaidyaHomeScreenState extends State<VaidyaHomeScreen> {
  static const String _host =
      'surendragrover--pranavaidya-gpu-server-pranavaidyagpu-consult.us-east.modal.run';
  static const String _apiUrl = 'https://$_host';

  final TextEditingController _ctrl = TextEditingController();
  final ScrollController _scroll = ScrollController();

  String _lang = 'English';
  String _tradition = 'Holistic Vaidya (Ayurveda + TCM + Unani)';
  bool _loading = false;
  List<Map<String, String>> _msgs = [];

  final List<String> _langs = [
    'Auto', 'English', 'Hindi', 'Sanskrit', 'Urdu',
    'Bengali', 'Arabic', 'Chinese', 'Spanish', 'French', 'Portuguese'
  ];

  final List<String> _traditions = [
    'Holistic Vaidya (Ayurveda + TCM + Unani)',
    'Classical Ayurveda',
    'Pure Traditional Chinese Medicine (TCM)',
    'Unani Tibb',
    'Traditional Home Remedies',
  ];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('pv_chat_history');
    if (raw != null) {
      final list = jsonDecode(raw) as List;
      setState(() {
        _msgs = list.map((e) => Map<String, String>.from(e)).toList();
      });
    }
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pv_chat_history', jsonEncode(_msgs));
  }

  bool _isRtl(String text, String lang) {
    if (lang == 'Urdu' || lang == 'Arabic') return true;
    return RegExp(r'[\u0600-\u06FF]').hasMatch(text);
  }
  Future<void> _send() async {
    final q = _ctrl.text.trim();
    if (q.isEmpty || _loading) return;
    setState(() {
      _msgs.add({'role': 'user', 'content': q, 'lang': _lang});
      _loading = true;
      _ctrl.clear();
    });
    _scrollDown();

    try {
      final res = await http.post(
        Uri.parse(_apiUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'message': q,
          'language': _lang,
          'tradition': _tradition,
          'prakriti': 'Unknown',
          'max_tokens': 550,
        }),
      ).timeout(const Duration(seconds: 150));

      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes));
        setState(() {
          _msgs.add({
            'role': 'assistant',
            'content': data['reply'] ?? 'No response received.',
            'lang': data['detected_language'] ?? _lang,
          });
        });
        await _saveHistory();
      } else {
        setState(() {
          _msgs.add({
            'role': 'assistant',
            'content': 'Server Error (${res.statusCode}). Please retry.',
            'lang': 'English',
          });
        });
      }
    } catch (_) {
      setState(() {
        _msgs.add({
          'role': 'assistant',
          'content': 'GPU warming up or timeout. Please tap send to retry.',
          'lang': 'English',
        });
      });
    } finally {
      setState(() => _loading = false);
      _scrollDown();
    }
  }

  void _scrollDown() {
    Future.delayed(const Duration(milliseconds: 200), () {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F2),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
        title: Row(
          children: [
            ClipOval(
              child: Image.asset(
                'assets/logo.jpeg',
                width: 34,
                height: 34,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.spa, color: Color(0xFFFFD54F)),
              ),
            ),
            const SizedBox(width: 10),
            const Text('PranVaidya AI', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Clear Chat',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('pv_chat_history');
              setState(() => _msgs.clear());
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: const Color(0xFFE8F5E9),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _drop(_lang, _langs, (v) => setState(() => _lang = v!)),
                _drop(_tradition, _traditions, (v) => setState(() => _tradition = v!)),
              ],
            ),
          ),
          Expanded(
            child: _msgs.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Welcome to PranVaidya AI! Describe your symptoms or ask about classical herbs in English or any of 10 global languages.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, color: Colors.black54),
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(14),
                    itemCount: _msgs.length,
                    itemBuilder: (_, i) {
                      final m = _msgs[i];
                      final isUser = m['role'] == 'user';
                      final txt = m['content'] ?? '';
                      final rtl = _isRtl(txt, m['lang'] ?? 'English');
                      return Align(
                        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 740),
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isUser ? const Color(0xFF2E7D32) : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 3)],
                          ),
                          child: Directionality(
                            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                            child: isUser
                                ? Text(txt, style: const TextStyle(color: Colors.white, fontSize: 15))
                                : MarkdownBody(data: txt, selectable: true),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 10),
                  Text('Consulting PranVaidya AI...'),
                ],
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Describe your symptoms or ask a question...',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FloatingActionButton(
                    backgroundColor: const Color(0xFF1B5E20),
                    foregroundColor: Colors.white,
                    onPressed: _loading ? null : _send,
                    child: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _drop(String val, List<String> items, ValueChanged<String?> onChanged) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: val,
          isDense: true,
          items: items.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 13)))).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
