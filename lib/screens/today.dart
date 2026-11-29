import 'package:flutter/material.dart';

import '../data/festivals.dart';
import '../data/repo.dart';
import '../data/store.dart';
import '../models/person.dart';
import '../theme.dart';
import '../widgets.dart';
import 'draft_sheet.dart';
import 'person_sheet.dart';

/// Who to give something to today.
/// Order: follow-ups (ch. 13), occasions, pings (ch. 20), ways to give (ch. 18, 19),
/// new people still building recognition (three modes, ch. 20).
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.onTalk});
  final VoidCallback onTalk;

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        if (store.loading && store.people.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (store.error != null && store.people.isEmpty) {
          return _Empty(text: 'Could not load.\n${store.error}', action: 'Try again', onTap: store.load);
        }
        if (store.people.isEmpty) {
          return _Empty(
            text: 'No one here yet.\nTalk about the people who changed your path, or import your list in Settings.',
            action: 'Start talking',
            onTap: onTalk,
          );
        }
        final follow = store.followUps;
        final occ = upcomingOccasions(store.people, days: 7);
        final due = store.due.take(10).toList();
        final building = store.building.take(6).toList();
        final sunday = DateTime.now().weekday == DateTime.sunday;
        final cold = store.people.where((p) => p.warmth == 'cold' && p.ring > 0 && !p.lost).length;

        return RefreshIndicator(
          onRefresh: store.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              if (sunday) ...[
                _Banner(
                  icon: Icons.event_note_rounded,
                  title: 'Sunday review',
                  text: '$cold people have gone cold. Look down the list and pick who to call this week.',
                ),
                const SizedBox(height: 16),
              ],
              if (follow.isNotEmpty) ...[
                const Label('Follow up now', color: Glow.gold),
                const SizedBox(height: 4),
                const Text('You met them in the last day. Thank them before they forget you.',
                    style: TextStyle(color: Glow.mist, fontSize: 12.5)),
                const SizedBox(height: 10),
                for (final p in follow) ...[_PingCard(person: p, kind: 'followup'), const SizedBox(height: 10)],
                const SizedBox(height: 14),
              ],
              if (occ.isNotEmpty) ...[
                const Label('This week'),
                const SizedBox(height: 10),
                for (final o in occ) ...[_PingCard(person: o.person, occasion: o), const SizedBox(height: 10)],
                const SizedBox(height: 14),
              ],
              Label(due.isEmpty ? 'All caught up' : 'Ping today'),
              const SizedBox(height: 10),
              if (due.isEmpty)
                const Text('Everyone is warm. Go meet someone new.', style: TextStyle(color: Glow.mist)),
              for (final p in due) ...[
                _PingCard(person: p, kind: p.slice == 'mentors' || p.board ? 'update' : 'ping'),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 14),
              const _Ideas(),
              if (building.isNotEmpty) ...[
                const SizedBox(height: 22),
                const Label('Still getting to know you'),
                const SizedBox(height: 4),
                const Text('New people need a message, a call and a meeting before they really know you.',
                    style: TextStyle(color: Glow.mist, fontSize: 12.5)),
                const SizedBox(height: 10),
                for (final p in building) _ModesRow(person: p),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Claude's ideas: intros between your people, and health, wealth, children chances.
class _Ideas extends StatelessWidget {
  const _Ideas();

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    final ideas = store.ideas;
    final intros = ideas?.intros.where((i) => store.byId(i.aId) != null && store.byId(i.bId) != null).toList() ?? [];
    final chances = ideas?.chances.where((c) => store.byId(c.personId) != null).toList() ?? [];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Expanded(child: Label('Ways to give')),
        TextButton.icon(
          onPressed: store.thinking
              ? null
              : () async {
                  try {
                    await store.think();
                  } catch (e) {
                    if (context.mounted) toast(context, 'Claude could not think: $e');
                  }
                },
          icon: store.thinking
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.auto_awesome_rounded, size: 16),
          label: Text(ideas == null ? 'Ask Claude' : 'Refresh'),
        ),
      ]),
      if (ideas == null)
        const Text('Claude reads your people and finds intros to make and moments to help.',
            style: TextStyle(color: Glow.mist, fontSize: 12.5)),
      if (ideas != null && intros.isEmpty && chances.isEmpty)
        const Text('Nothing clear yet. Tell Claude more about what people need.',
            style: TextStyle(color: Glow.mist, fontSize: 12.5)),
      for (final i in intros)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Avatar(store.byId(i.aId)!, size: 34),
                  const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.link_rounded, color: Glow.gold, size: 18)),
                  Avatar(store.byId(i.bId)!, size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('${store.byId(i.aId)!.firstName} and ${store.byId(i.bId)!.firstName}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(i.why, style: const TextStyle(color: Glow.haze, fontSize: 13.5, height: 1.4)),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => showDraft(context, store.byId(i.aId)!, introTo: store.byId(i.bId)),
                  child: const Text('Draft the intro'),
                ),
              ]),
            ),
          ),
        ),
      for (final c in chances)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Card(
            child: ListTile(
              leading: Avatar(store.byId(c.personId)!, size: 38),
              title: Text(store.byId(c.personId)!.name),
              subtitle: Text(c.idea, style: const TextStyle(color: Glow.haze)),
              onTap: () => showPersonSheet(context, store.byId(c.personId)!),
            ),
          ),
        ),
    ]);
  }
}

class _ModesRow extends StatelessWidget {
  const _ModesRow({required this.person});
  final Person person;
  @override
  Widget build(BuildContext context) {
    final p = person;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Avatar(p, size: 38),
      title: Text(p.name),
      subtitle: Text('${p.modes.length} of 3 done', style: const TextStyle(color: Glow.mist, fontSize: 12.5)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final m in const ['text', 'call', 'met'])
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Icon(
              {'text': Icons.chat_bubble_rounded, 'call': Icons.call_rounded, 'met': Icons.handshake_rounded}[m],
              size: 18,
              color: p.modes.contains(m) ? Glow.gold : Glow.dim,
            ),
          ),
      ]),
      onTap: () => showPersonSheet(context, p),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Glow.goldSoft,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Glow.gold.withValues(alpha: 0.35)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: Glow.gold),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(text, style: const TextStyle(color: Glow.haze, fontSize: 13, height: 1.4)),
            ]),
          ),
        ]),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text, required this.action, required this.onTap});
  final String text;
  final String action;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Glow.haze, height: 1.5)),
            const SizedBox(height: 18),
            FilledButton(onPressed: onTap, child: Text(action)),
          ]),
        ),
      );
}

class _PingCard extends StatelessWidget {
  const _PingCard({required this.person, this.occasion, this.kind = 'ping'});
  final Person person;
  final Occasion? occasion;
  final String kind;

  String get _when {
    final o = occasion;
    if (o == null) return kind == 'followup' ? 'met ${agoText(person.daysSince)}' : agoText(person.daysSince);
    final d = o.daysAway;
    final day = d == 0 ? 'today' : (d == 1 ? 'tomorrow' : 'in $d days');
    return '${o.label} $day';
  }

  @override
  Widget build(BuildContext context) {
    final p = person;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => showPersonSheet(context, p),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Avatar(p),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(
                        child: Text(p.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      ),
                      if (p.pinned) ...[const SizedBox(width: 6), const Pill('#1', gold: true)],
                      if (p.board) ...[const SizedBox(width: 6), const Pill('Lifeline')],
                    ]),
                    const SizedBox(height: 2),
                    Text(
                      [p.relation, _when].where((s) => s.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: occasion != null || kind == 'followup' ? Glow.gold : Glow.mist, fontSize: 13),
                    ),
                  ]),
                ),
              ]),
              if (p.toTell.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text('Tell them: ${p.toTell}', style: const TextStyle(color: Glow.haze, fontSize: 13, height: 1.4)),
              ],
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => showDraft(context, p, kind: kind, occasion: occasion?.label),
                    child: Text(const {'followup': 'Thank you', 'update': 'Life update'}[kind] ?? 'Draft'),
                  ),
                ),
                if (phoneOf(p) != null) ...[
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'Send on WhatsApp',
                    icon: const WhatsAppIcon(),
                    onPressed: () async {
                      final ok = await openWhatsApp(p, quickText(p, kind, occasion: occasion?.label));
                      if (!ok) return;
                      await Repo.addMode(p, 'text');
                      await Repo.logTouch(p.id!, kind: kind == 'followup' ? 'followup' : 'ping');
                      await Store.instance.load();
                      if (context.mounted) toast(context, 'Opened WhatsApp. Marked ${p.firstName} as messaged.');
                    },
                  ),
                ],
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      if (kind == 'followup') await Repo.addMode(p, 'text');
                      await Repo.logTouch(p.id!, kind: kind == 'followup' ? 'followup' : 'ping');
                      await Store.instance.load();
                      if (context.mounted) toast(context, 'Logged. Clock reset for ${p.firstName}.');
                    },
                    child: const Text('Pinged'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Snooze a week',
                  icon: const Icon(Icons.snooze_rounded, color: Glow.mist),
                  onPressed: () async {
                    await Repo.snooze(p.id!, 7);
                    await Store.instance.load();
                    if (context.mounted) toast(context, 'Snoozed ${p.firstName} for a week.');
                  },
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
