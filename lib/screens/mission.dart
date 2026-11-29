import 'package:flutter/material.dart';

import '../data/repo.dart';
import '../data/store.dart';
import '../models/person.dart';
import '../theme.dart';
import '../widgets.dart';
import 'person_sheet.dart';

/// Relationship Action Plan (Never Eat Alone, ch. 3):
/// goals for 90 days, 1 year and 3 years, the people who can help with each,
/// and your lifeline (Who's Got Your Back): 3 to 5 people who have your back.
class MissionScreen extends StatelessWidget {
  const MissionScreen({super.key});

  Future<void> _editGoal(BuildContext context, {Goal? goal, String horizon = '90d'}) async {
    final text = TextEditingController(text: goal?.text ?? '');
    var h = goal?.horizon ?? horizon;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Glow.bg2,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(c).viewInsets.bottom + 28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Label(goal == null ? 'New goal' : 'Edit goal', color: Glow.gold),
            const SizedBox(height: 4),
            const Text('Specific, believable, a little scary. Write the number and the date.',
                style: TextStyle(color: Glow.mist, fontSize: 12.5)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final e in horizonNames.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: h == e.key,
                  showCheckmark: false,
                  onSelected: (_) => set(() => h = e.key),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: text,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(hintText: 'e.g. Land a healthcare strategy offer in Boston by May 2027'),
            ),
            const SizedBox(height: 14),
            Row(children: [
              if (goal != null)
                TextButton(
                  onPressed: () async {
                    await Repo.deleteGoal(goal.id!);
                    if (c.mounted) Navigator.pop(c, true);
                  },
                  child: const Text('Delete', style: TextStyle(color: Glow.danger)),
                ),
              const Spacer(),
              FilledButton(
                onPressed: () async {
                  if (text.text.trim().isEmpty) return;
                  final g = goal ?? Goal(horizon: h, text: '');
                  g
                    ..horizon = h
                    ..text = text.text.trim();
                  await Repo.saveGoal(g);
                  if (c.mounted) Navigator.pop(c, true);
                },
                child: const Text('Save'),
              ),
            ]),
          ]),
        ),
      ),
    );
    if (saved == true) await Store.instance.load();
  }

  Future<void> _pickPeople(BuildContext context, {required String title, required Set<String> selected,
      required Future<void> Function(Set<String>) onDone, int? max}) async {
    final store = Store.instance;
    final chosen = {...selected};
    final list = store.people.where((p) => !p.lost).toList()..sort((a, b) => a.name.compareTo(b.name));
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Glow.bg2,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => StatefulBuilder(
        builder: (c, set) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          maxChildSize: 0.95,
          builder: (c, scroll) => Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 6),
              child: Row(children: [
                Expanded(child: Label(title, color: Glow.gold)),
                TextButton(
                  onPressed: () async {
                    await onDone(chosen);
                    if (c.mounted) Navigator.pop(c);
                  },
                  child: const Text('Done'),
                ),
              ]),
            ),
            Expanded(
              child: ListView(controller: scroll, children: [
                for (final p in list)
                  CheckboxListTile(
                    value: chosen.contains(p.id),
                    activeColor: Glow.gold,
                    checkColor: Glow.goldInk,
                    secondary: Avatar(p, size: 34),
                    title: Text(p.name),
                    subtitle: Text(p.relation, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Glow.mist)),
                    onChanged: (v) => set(() {
                      if (v == true) {
                        if (max == null || chosen.length < max) chosen.add(p.id!);
                      } else {
                        chosen.remove(p.id);
                      }
                    }),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final help = {for (final g in store.ideas?.goalHelp ?? const <GoalHelp>[]) g.goalId: g};
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          children: [
            const Text('Know where you are going. Then find the people who can help you get there.',
                style: TextStyle(color: Glow.mist)),
            const SizedBox(height: 18),

            // Board of Advisors
            Row(children: [
              const Expanded(child: Label('Your lifeline: who has your back', color: Glow.gold)),
              TextButton(
                onPressed: () => _pickPeople(
                  context,
                  title: 'Pick up to 5 advisors',
                  max: 5,
                  selected: store.board.map((p) => p.id!).toSet(),
                  onDone: (ids) async {
                    for (final p in store.people) {
                      final want = ids.contains(p.id);
                      if (p.board != want) {
                        p.board = want;
                        await Repo.save(p);
                      }
                    }
                    await store.load();
                  },
                ),
                child: Text(store.board.isEmpty ? 'Choose' : 'Change'),
              ),
            ]),
            const Text('3 to 5 people who cheer you on and hold you accountable. Update them often.',
                style: TextStyle(color: Glow.mist, fontSize: 12.5)),
            const SizedBox(height: 10),
            if (store.board.isNotEmpty)
              SizedBox(
                height: 86,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final p in store.board)
                    GestureDetector(
                      onTap: () => showPersonSheet(context, p),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: Column(children: [
                          Avatar(p, size: 52),
                          const SizedBox(height: 6),
                          Text(p.firstName, style: const TextStyle(fontSize: 12)),
                        ]),
                      ),
                    ),
                ]),
              ),

            const SizedBox(height: 22),
            Row(children: [
              const Expanded(child: Label('Goals')),
              TextButton.icon(
                onPressed: store.thinking || store.goals.isEmpty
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
                label: const Text('Who can help?'),
              ),
            ]),
            for (final h in horizonNames.entries) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Text(h.value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16))),
                IconButton(
                  tooltip: 'Add a ${h.value} goal',
                  icon: const Icon(Icons.add_circle_outline_rounded, color: Glow.gold),
                  onPressed: () => _editGoal(context, horizon: h.key),
                ),
              ]),
              for (final g in store.goals.where((g) => g.horizon == h.key))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 6, 12, 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Checkbox(
                            value: g.done,
                            activeColor: Glow.gold,
                            checkColor: Glow.goldInk,
                            onChanged: (v) async {
                              g.done = v ?? false;
                              await Repo.saveGoal(g);
                              await store.load();
                            },
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _editGoal(context, goal: g),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(g.text,
                                    style: TextStyle(
                                        height: 1.35,
                                        decoration: g.done ? TextDecoration.lineThrough : null,
                                        color: g.done ? Glow.dim : Glow.ink)),
                              ),
                            ),
                          ),
                        ]),
                        Padding(
                          padding: const EdgeInsets.only(left: 12, top: 6),
                          child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                            for (final id in {...g.personIds, ...?help[g.id]?.personIds})
                              if (store.byId(id) != null)
                                ActionChip(
                                  avatar: CircleAvatar(backgroundColor: store.byId(id)!.color, radius: 5),
                                  label: Text(store.byId(id)!.firstName),
                                  onPressed: () => showPersonSheet(context, store.byId(id)!),
                                ),
                            ActionChip(
                              avatar: const Icon(Icons.person_add_alt_rounded, size: 16, color: Glow.gold),
                              label: const Text('Who helps'),
                              onPressed: () => _pickPeople(
                                context,
                                title: 'Who can help with this?',
                                selected: g.personIds.toSet(),
                                onDone: (ids) async {
                                  g.personIds = ids.toList();
                                  await Repo.saveGoal(g);
                                  await store.load();
                                },
                              ),
                            ),
                          ]),
                        ),
                        if (help[g.id] != null && help[g.id]!.why.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(left: 12, top: 8),
                            child: Text('Claude: ${help[g.id]!.why}',
                                style: const TextStyle(color: Glow.mist, fontSize: 12.5, height: 1.4)),
                          ),
                      ]),
                    ),
                  ),
                ),
              if (!store.goals.any((g) => g.horizon == h.key))
                const Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: Text('No goal yet.', style: TextStyle(color: Glow.dim)),
                ),
            ],
          ],
        );
      },
    );
  }
}
