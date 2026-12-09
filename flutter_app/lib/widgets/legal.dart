import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n.dart';
import '../theme.dart';

const termsUrl = 'https://pranvaidya.com/terms-ond-conditions/';
const privacyUrl = 'https://pranvaidya.com/privacy/';

Future<void> openLegal(String url) async {
  await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}

String _t(String k, String fallback) {
  final v = tr(k);
  return v == k ? fallback : v;
}

/// "By signing up, you agree to our Terms & Conditions and Privacy Policy."
class LegalNotice extends StatefulWidget {
  final Color color;
  const LegalNotice({super.key, required this.color});
  @override
  State<LegalNotice> createState() => _LegalNoticeState();
}

class _LegalNoticeState extends State<LegalNotice> {
  late final TapGestureRecognizer _terms = TapGestureRecognizer()..onTap = () => openLegal(termsUrl);
  late final TapGestureRecognizer _privacy = TapGestureRecognizer()..onTap = () => openLegal(privacyUrl);

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const link = TextStyle(color: PV.teal, fontWeight: FontWeight.w700, decoration: TextDecoration.underline);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text.rich(
        TextSpan(
          style: TextStyle(fontSize: 13, height: 1.5, color: widget.color.withOpacity(0.85)),
          children: [
            TextSpan(text: _t('agreePrefix', 'By signing up, you agree to our ')),
            TextSpan(text: _t('termsLink', 'Terms & Conditions'), style: link, recognizer: _terms),
            TextSpan(text: _t('andWord', ' and ')),
            TextSpan(text: _t('privacyLink', 'Privacy Policy'), style: link, recognizer: _privacy),
            TextSpan(text: _t('agreeSuffix', '.')),
          ],
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// Small "Terms · Privacy" links for the profile card.
class LegalLinks extends StatelessWidget {
  final Color color;
  const LegalLinks({super.key, required this.color});
  @override
  Widget build(BuildContext context) {
    final st = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color, decoration: TextDecoration.underline);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      InkWell(onTap: () => openLegal(termsUrl), child: Text(_t('termsLink', 'Terms & Conditions'), style: st)),
      Text('  ·  ', style: TextStyle(color: color)),
      InkWell(onTap: () => openLegal(privacyUrl), child: Text(_t('privacyLink', 'Privacy Policy'), style: st)),
    ]);
  }
}
