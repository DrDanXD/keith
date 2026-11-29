import 'package:flutter/material.dart';

import '../data/repo.dart';
import '../data/store.dart';
import '../models/person.dart';
import '../theme.dart';
import '../widgets.dart';
import 'person_edit.dart';

/// Everyone, grouped by slice. Swipe left to delete.
class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key});
  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  String _q = '';
  String _side = 'all'; // all, personal, professional

  bool _match(Person p) {
    if (_side == 'personal' && p.isProfessional) return false;
    if (_side == 'professional' && !p.isProfessional) return false;
    if (_q.isEmpty) return true;
    final q = _q.toLowerCase();
    return '${p.name} ${p.relation} ${p.city} ${p.story}'.toLowerCase().contains(q);
  }

  Future<void> _delete(Person p) async {
    final ok = await confirm(context, 'Delete ${p.name}?', 'This removes them and their history. You cannot undo it.');
    if (!ok) return;
    await Repo.delete(p.id!);
    await Store.instance.load();
    if (mounted) toast(context, '${p.name} deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        backgroundColor: Glow.gold,
        foregroundColor: Glow.goldInk,
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PersonEditScreen())),
        child: const Icon(Icons.add_rounded),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final list = store.people.where(_match).toList();
          final pinned = list.where((p) => p.pinned).toList();
          final groups = <Slice, List<Person>>{};
          for (final s in slices) {
            final inSlice = list.where((p) => !p.pinned && p.slice == s.id).toList()
              ..sort((a, b) => a.ring != b.ring ? a.ring.compareTo(b.ring) : a.name.compareTo(b.name));
            if (inSlice.isNotEmpty) groups[s] = inSlice;
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              TextField(
                onChanged: (v) => setState(() => _q = v.trim()),
                decoration: const InputDecoration(
                  hintText: 'Search names, cities, stories',
                  prefixIcon: Icon(Icons.search_rounded, color: Glow.mist),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                for (final s in const [('all', 'All'), ('personal', 'Personal'), ('professional', 'Professional')])
                  ChoiceChip(
                    label: Text(s.$2),
                    selected: _side == s.$1,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _side = s.$1),
                  ),
              ]),
              const SizedBox(height: 8),
              Text('${list.length} people', style: const TextStyle(color: Glow.dim, fontSize: 12)),
              if (pinned.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Label('Your #1', color: Glow.gold),
                const SizedBox(height: 8),
                for (final p in pinned) _row(p),
              ],
              for (final e in groups.entries) ...[
                const SizedBox(height: 18),
                Label('${e.key.label} · ${e.value.length}'),
                const SizedBox(height: 8),
                for (final p in e.value) _row(p),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _row(Person p) {
    return Dismissible(
      key: ValueKey(p.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        await _delete(p);
        return false; // the list reloads itself
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete_outline_rounded, color: Glow.danger),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading: Avatar(p, size: 40),
        title: Text(p.name, style: TextStyle(color: p.lost ? Glow.dim : Glow.ink, fontWeight: FontWeight.w500)),
        subtitle: Text(
          [p.relation, p.city].where((s) => s.isNotEmpty).join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Glow.mist, fontSize: 12.5),
        ),
        trailing: phoneOf(p) != null && !p.lost
            ? IconButton(
                tooltip: 'WhatsApp ${p.firstName}',
                icon: const WhatsAppIcon(),
                onPressed: () async {
                  final ok = await openWhatsApp(p, quickText(p, 'ping'));
                  if (!ok) return;
                  await Repo.logTouch(p.id!, kind: 'text');
                  await Store.instance.load();
                },
              )
            : Text(ringNames[p.ring] ?? '', style: const TextStyle(color: Glow.dim, fontSize: 12)),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PersonEditScreen(person: p))),
      ),
    );
  }
}
