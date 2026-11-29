import 'package:flutter/material.dart';

import '../data/store.dart';
import '../models/person.dart';
import '../theme.dart';
import '../widgets.dart';
import 'person_sheet.dart';

/// Your family tree. Built from the Family slice.
/// Set each person's "parent in the tree" on their edit screen.
class FamilyTreeScreen extends StatelessWidget {
  const FamilyTreeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Family tree')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final family = store.people.where((p) => p.slice == 'family' || p.parentId != null).toList();
          final ids = family.map((p) => p.id).toSet();
          final kids = <String?, List<Person>>{};
          for (final p in family) {
            final parent = ids.contains(p.parentId) ? p.parentId : null;
            kids.putIfAbsent(parent, () => []).add(p);
          }
          for (final l in kids.values) {
            l.sort((a, b) => a.name.compareTo(b.name));
          }
          // Group the top of the tree by side ("Amma's side", "Dad's side").
          final roots = kids[null] ?? [];
          final sides = <String, List<Person>>{};
          for (final r in roots) {
            sides.putIfAbsent(r.treeNote.isEmpty ? 'Family' : r.treeNote, () => []).add(r);
          }
          if (family.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'No family yet.\nTalk about your family on the Talk tab, then set who is whose child on each person.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Glow.haze, height: 1.5),
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              const Text('Tap someone to see their card. Edit a person to set their parent and side.',
                  style: TextStyle(color: Glow.mist, fontSize: 12.5)),
              for (final side in sides.entries) ...[
                const SizedBox(height: 18),
                Label(side.key, color: Glow.gold),
                const SizedBox(height: 6),
                for (final r in side.value) _Branch(person: r, kids: kids, depth: 0),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Branch extends StatelessWidget {
  const _Branch({required this.person, required this.kids, required this.depth});
  final Person person;
  final Map<String?, List<Person>> kids;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final children = kids[person.id] ?? const <Person>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showPersonSheet(context, person),
        child: Padding(
          padding: EdgeInsets.only(left: depth * 22.0, top: 6, bottom: 6),
          child: Row(children: [
            if (depth > 0)
              Container(width: 14, height: 1, color: Glow.line, margin: const EdgeInsets.only(right: 6)),
            Avatar(person, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(person.name, style: const TextStyle(fontWeight: FontWeight.w500)),
                if (person.relation.isNotEmpty)
                  Text(person.relation,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Glow.mist, fontSize: 12)),
              ]),
            ),
          ]),
        ),
      ),
      if (children.isNotEmpty)
        Container(
          margin: EdgeInsets.only(left: depth * 22.0 + 18),
          decoration: const BoxDecoration(border: Border(left: BorderSide(color: Glow.line))),
          child: Column(children: [
            for (final c in children) _Branch(person: c, kids: kids, depth: 1),
          ]),
        ),
    ]);
  }
}
