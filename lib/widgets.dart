import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models/person.dart';
import 'theme.dart';

class Avatar extends StatelessWidget {
  const Avatar(this.person, {super.key, this.size = 44});
  final Person person;
  final double size;

  @override
  Widget build(BuildContext context) {
    final warm = person.warmth;
    final ring = switch (warm) {
      'warm' => Glow.gold,
      'cooling' => Glow.haze,
      _ => Glow.line,
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: person.pinned ? Glow.goldSoft : Glow.glass,
        border: Border.all(color: ring, width: 1.4),
      ),
      child: Text(
        person.initials,
        style: TextStyle(fontSize: size * 0.34, fontWeight: FontWeight.w600, color: person.pinned ? Glow.gold : Glow.ink),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.gold = false});
  final String text;
  final bool gold;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: gold ? Glow.goldSoft : Glow.glass,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: gold ? Glow.gold.withValues(alpha: 0.4) : Glow.line),
        ),
        child: Text(text, style: TextStyle(fontSize: 11, color: gold ? Glow.gold : Glow.haze)),
      );
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}

Future<bool> confirm(BuildContext context, String title, String body, {String yes = 'Delete'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: Glow.bg2,
      title: Text(title),
      content: Text(body, style: const TextStyle(color: Glow.haze)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(yes, style: const TextStyle(color: Glow.danger)),
        ),
      ],
    ),
  );
  return r == true;
}


/// A short ready-to-send line for one-tap WhatsApp. Claude writes fuller drafts in the draft sheet.
String quickText(Person p, String kind, {String? occasion}) {
  final n = p.firstName;
  if (occasion != null) return occasion == 'Birthday' ? 'Happy birthday $n!' : 'Happy $occasion $n!';
  switch (kind) {
    case 'followup':
      return 'Hey $n! Really enjoyed meeting you. Thank you for your time.';
    case 'update':
      return p.toTell.isNotEmpty ? 'Hi $n! Quick update: ${p.toTell}.' : 'Hi $n! Thinking of you. A quick update from my side soon.';
    default:
      return p.toTell.isNotEmpty ? 'Hey $n! ${p.toTell}.' : 'Hey $n! Was thinking of you. How have you been?';
  }
}

/// Digits of the person's phone, or null if there is no usable number.
String? phoneOf(Person p) {
  final d = p.contact.replaceAll(RegExp(r'\D'), '');
  return d.length >= 8 ? d : null;
}

/// Opens WhatsApp to this person with [text] filled in. Returns false if they have no number.
Future<bool> openWhatsApp(Person p, String text) async {
  final ph = phoneOf(p);
  if (ph == null) return false;
  final uri = Uri.parse('https://wa.me/$ph?text=${Uri.encodeComponent(text)}');
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// WhatsApp mark, drawn so it needs no extra package.
class WhatsAppIcon extends StatelessWidget {
  const WhatsAppIcon({super.key, this.size = 18, this.color = const Color(0xFF25D366)});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => Icon(Icons.chat_rounded, size: size, color: color);
}
