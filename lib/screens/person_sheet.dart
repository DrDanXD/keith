import 'package:flutter/material.dart';

import '../data/repo.dart';
import '../data/store.dart';
import '../models/person.dart';
import '../theme.dart';
import '../widgets.dart';
import 'draft_sheet.dart';
import 'person_edit.dart';

/// The card that slides up when you tap someone on the Earth.
/// It doubles as "Do your homework" (ch. 7): everything to know before you reach out.
Future<void> showPersonSheet(BuildContext context, Person p) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xF20B0F10),
    barrierColor: Colors.black26,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (_) => PersonSheet(person: p),
  );
}

class PersonSheet extends StatefulWidget {
  const PersonSheet({super.key, required this.person});
  final Person person;
  @override
  State<PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends State<PersonSheet> {
  Person get p => widget.person;

  Future<void> _mode(String m) async {
    if (p.modes.contains(m)) return;
    await Repo.addMode(p, m);
    if (m != 'text') await Repo.logTouch(p.id!, kind: m);
    await Store.instance.load();
    if (mounted) setState(() {});
  }

  Widget _line(String label, String text) => text.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text.rich(TextSpan(children: [
            TextSpan(text: '$label  ', style: const TextStyle(color: Glow.mist, fontSize: 12)),
            TextSpan(text: text, style: const TextStyle(color: Glow.haze, height: 1.4, fontSize: 14)),
          ])),
        );

  @override
  Widget build(BuildContext context) {
    final c = p.color;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: Glow.line, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Container(
                width: 50,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: c, width: 2),
                  boxShadow: [BoxShadow(color: c.withValues(alpha: 0.45), blurRadius: 18)],
                ),
                child: Text(p.initials, style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 17)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    [sliceOf(p.slice).label, if (p.city.isNotEmpty) p.city, ringNames[p.ring]!].join(' · '),
                    style: const TextStyle(color: Glow.mist, fontSize: 13),
                  ),
                ]),
              ),
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined, color: Glow.haze),
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => PersonEditScreen(person: p)));
                },
              ),
            ]),
            const SizedBox(height: 4),
            Text('Last talked ${agoText(p.daysSince)}', style: const TextStyle(color: Glow.dim, fontSize: 12)),
            _line('Who', p.relation),
            _line('Story', p.story),
            _line('Tell them', p.toTell),
            _line('Give', p.give),
            _line('They need', p.needs),
            _line('Chance to help', p.chance),
            if (p.ring > 0) ...[
              const SizedBox(height: 16),
              const Label('Three modes'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final m in modeNames.entries)
                  FilterChip(
                    label: Text(m.value),
                    selected: p.modes.contains(m.key),
                    showCheckmark: true,
                    checkmarkColor: Glow.goldInk,
                    onSelected: (_) => _mode(m.key),
                  ),
              ]),
            ],
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    await Repo.logTouch(p.id!, kind: 'ping');
                    await Store.instance.load();
                    if (context.mounted) {
                      Navigator.pop(context);
                      toast(context, 'Logged. Clock reset for ${p.firstName}.');
                    }
                  },
                  child: const Text('Pinged'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('Draft with Claude'),
                  onPressed: () => showDraft(context, p, kind: p.isProfessional && p.slice == 'mentors' ? 'update' : 'ping'),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
