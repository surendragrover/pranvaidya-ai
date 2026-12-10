import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// PranVaidya Classical Knowledge Base (assets/kb/kb_en.json).
/// Common conditions are answered from this reviewed text first, instantly and offline.
/// Only questions that match nothing here go to the AI engine.
class KbService {
  static Map<String, dynamic>? _ui;
  static List<Map<String, dynamic>> _conditions = [];
  static bool _loaded = false;

  static Future<void> _load() async {
    if (_loaded) return;
    try {
      final raw = await rootBundle.loadString('assets/kb/kb_en.json');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      _ui = Map<String, dynamic>.from(data['_ui'] as Map);
      _conditions = (data['conditions'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      _conditions = [];
    }
    _loaded = true;
  }

  static bool _hit(String text, String kw) {
    final k = kw.toLowerCase();
    if (RegExp(r'^[a-z0-9 ]+$').hasMatch(k) && k.length <= 4) {
      // short words like "bp", "uti", "tsh" must match as whole words
      return RegExp('(^|[^a-z0-9])${RegExp.escape(k)}(\$|[^a-z0-9])').hasMatch(text);
    }
    return text.contains(k);
  }

  /// Returns a ready answer in markdown, or null when nothing matches.
  static Future<String?> answer(String message) async {
    await _load();
    if (_conditions.isEmpty) return null;
    final text = ' ${message.toLowerCase()} ';
    Map<String, dynamic>? best;
    int bestScore = 0;
    for (final c in _conditions) {
      final kws = (c['keywords'] as List).map((e) => e.toString());
      int score = 0;
      for (final k in kws) {
        if (_hit(text, k)) score = score < k.length ? k.length : score;
      }
      if (score == 0) continue;
      if (c['emergency'] == true) score += 1000; // emergencies always win
      if (score > bestScore) {
        bestScore = score;
        best = c;
      }
    }
    return best == null ? null : _render(best);
  }

  static String _list(String key, Map<String, dynamic> c) {
    final items = c[key];
    if (items is! List || items.isEmpty) return '';
    final b = StringBuffer('\n**${_ui![key]}**\n');
    for (final i in items) {
      b.writeln('- $i');
    }
    return b.toString();
  }

  static String _render(Map<String, dynamic> c) {
    final ui = _ui!;
    final b = StringBuffer();
    if (c['emergency'] == true) {
      b.writeln('## ${ui['emergency_title']}');
      b.writeln('\n**${c['name']}**\n');
      b.writeln('${c['red_flags']}');
      if (c['doctor'] != null) b.writeln('\n**${ui['doctor']}:** ${c['doctor']}');
      return b.toString().trim();
    }
    b.writeln('## ${c['name']}');
    if (c['red_flags'] != null) b.writeln('\n> **${ui['warning']}:** ${c['red_flags']}');
    if (c['about'] != null) b.writeln('\n**${ui['about']}**\n${c['about']}');
    for (final k in ['ayurveda', 'home', 'unani', 'tcm', 'pathya', 'apathya', 'lifestyle']) {
      b.write(_list(k, c));
    }
    b.writeln('\n_${ui['dose_note']}_');
    if (c['caution'] != null) b.writeln('\n**${ui['caution']}:** ${c['caution']}');
    if (c['doctor'] != null) b.writeln('\n**${ui['doctor']}:** ${c['doctor']}');
    b.writeln('\n_${ui['disclaimer']}_');
    return b.toString().trim();
  }
}
