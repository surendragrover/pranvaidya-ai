import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// PranVaidya Classical Knowledge Base (assets/kb/kb_<lang>.json, English fallback).
/// Common conditions are answered from this reviewed text first, instantly and offline.
/// Only questions that match nothing here go to the AI engine.
class KbService {
  static const Map<String, String> _codes = {
    'English': 'en', 'Hindi': 'hi', 'Sanskrit': 'sa', 'Urdu': 'ur', 'Bengali': 'bn',
    'Arabic': 'ar', 'Chinese': 'zh', 'Spanish': 'es', 'French': 'fr', 'Portuguese': 'pt',
  };
  static final Map<String, Map<String, dynamic>> _ui = {};
  static final Map<String, List<Map<String, dynamic>>> _conds = {};

  static Future<String> _load(String language) async {
    final code = _codes[language] ?? 'en';
    if (_conds.containsKey(code)) return code;
    try {
      final raw = await rootBundle.loadString('assets/kb/kb_$code.json');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      _ui[code] = Map<String, dynamic>.from(data['_ui'] as Map);
      _conds[code] = (data['conditions'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      return code;
    } catch (_) {
      if (code == 'en') {
        _conds['en'] = [];
        return 'en';
      }
      return _load('English'); // language file missing: fall back to English
    }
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
  static Future<String?> answer(String message, {String language = 'English'}) async {
    final code = await _load(language);
    final conditions = _conds[code] ?? const [];
    if (conditions.isEmpty) return null;
    final text = ' ${message.toLowerCase()} ';
    Map<String, dynamic>? best;
    int bestScore = 0;
    for (final c in conditions) {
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
    return best == null ? null : _render(best, _ui[code]!);
  }

  static String _list(String key, Map<String, dynamic> c, Map<String, dynamic> ui) {
    final items = c[key];
    if (items is! List || items.isEmpty) return '';
    final b = StringBuffer('\n**${ui[key]}**\n');
    for (final i in items) {
      b.writeln('- $i');
    }
    return b.toString();
  }

  static String _render(Map<String, dynamic> c, Map<String, dynamic> ui) {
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
      b.write(_list(k, c, ui));
    }
    b.writeln('\n_${ui['dose_note']}_');
    if (c['caution'] != null) b.writeln('\n**${ui['caution']}:** ${c['caution']}');
    if (c['doctor'] != null) b.writeln('\n**${ui['doctor']}:** ${c['doctor']}');
    b.writeln('\n_${ui['disclaimer']}_');
    return b.toString().trim();
  }
}
