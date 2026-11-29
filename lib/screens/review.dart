import 'package:flutter/material.dart';

import '../data/festivals.dart';
import '../data/repo.dart';
import '../data/store.dart';
import '../models/person.dart';
import '../theme.dart';
import '../widgets.dart';

/// Claude's proposals. Nothing is saved until you tap Save.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.dump, required this.proposals});
  final String dump;
  final List<Map<String, dynamic>> proposals;
  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final List<bool> _keep = List.filled(widget.proposals.length, true);
  bool _saving = false;

  String _s(Map m, String k) => (m[k] ?? '').toString().trim();

  static const _roleIds = {'mentor', 'investor', 'doctor', 'pet', 'industry', 'founder', 'lawyer', 'politics', 'media', 'connector', 'peer'};
  List<String> _roles(Map m) => ((m['roles'] as List?) ?? const []).map((e) => '$e').where(_roleIds.contains).toSet().toList();

  String _join(String a, String b) {
    if (b.isEmpty || a.contains(b)) return a;
    if (a.isEmpty) return b;
    return '$a $b';
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    var n = 0;
    try {
      for (var i = 0; i < widget.proposals.length; i++) {
        if (!_keep[i]) continue;
        final m = widget.proposals[i];
        final existing = Store.instance.byId(m['match_id']?.toString());
        final celebrates = ((m['celebrates'] as List?) ?? const []).map((e) => e.toString()).toList();
        final Person p;
        if (existing != null) {
          // Update: add new facts, never wipe old ones.
          final oldCity = existing.city;
          p = existing
            ..city = _s(m, 'city').isEmpty ? existing.city : _s(m, 'city')
            ..relation = existing.relation.isEmpty ? _s(m, 'relation') : existing.relation
            ..story = _join(existing.story, _s(m, 'story'))
            ..toTell = _join(existing.toTell, _s(m, 'to_tell'))
            ..give = _join(existing.give, _s(m, 'give'))
            ..birthday = _s(m, 'birthday').isEmpty ? existing.birthday : _s(m, 'birthday')
            ..celebrates = {...existing.celebrates, ...celebrates}.toList()
            ..needs = _join(existing.needs, _s(m, 'needs'))
            ..chance = _join(existing.chance, _s(m, 'chance'))
            ..lost = m['lost'] == true ? true : existing.lost
            ..roles = {...existing.roles, ..._roles(m)}.toList();
          final newCity = _s(m, 'city');
          if (newCity.isNotEmpty && m['lat'] is num && newCity.toLowerCase() != oldCity.toLowerCase()) {
            p
              ..lat = (m['lat'] as num).toDouble()
              ..lng = (m['lng'] as num?)?.toDouble();
          } else if (existing.lat == null && m['lat'] is num) {
            p
              ..lat = (m['lat'] as num).toDouble()
              ..lng = (m['lng'] as num?)?.toDouble();
          }
        } else {
          p = Person(
            name: _s(m, 'name'),
            slice: _s(m, 'slice').isEmpty ? 'friends' : _s(m, 'slice'),
            ring: ((m['ring'] as num?)?.toInt() ?? 2).clamp(0, 3).toInt(),
            city: _s(m, 'city'),
            relation: _s(m, 'relation'),
            story: _s(m, 'story'),
            toTell: _s(m, 'to_tell'),
            give: _s(m, 'give'),
            birthday: _s(m, 'birthday').isEmpty ? null : _s(m, 'birthday'),
            celebrates: {'new_year', ...celebrates}.toList(),
            lost: m['lost'] == true,
            lat: (m['lat'] as num?)?.toDouble(),
            lng: (m['lng'] as num?)?.toDouble(),
            needs: _s(m, 'needs'),
            chance: _s(m, 'chance'),
            roles: _roles(m),
            createdAt: DateTime.now(),
          );
        }
        final saved = await Repo.save(p);
        if (m['met_today'] == true && saved.id != null) {
          await Repo.logTouch(saved.id!, kind: 'met', note: _s(m, 'story'));
          await Repo.addMode(saved, 'met'); // face to face counts (three modes)
        }
        n++;
      }
      await Repo.saveDump(widget.dump);
      await Store.instance.load();
      if (!mounted) return;
      toast(context, n == 1 ? 'Saved 1 person.' : 'Saved $n people.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        toast(context, 'Could not save: $e');
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = _keep.where((k) => k).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Claude heard')),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
        itemCount: widget.proposals.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final m = widget.proposals[i];
          final existing = Store.instance.byId(m['match_id']?.toString());
          final slice = sliceOf(_s(m, 'slice'));
          final ring = ((m['ring'] as num?)?.toInt() ?? 2).clamp(0, 3).toInt();
          final fests = ((m['celebrates'] as List?) ?? const [])
              .map((e) => e.toString())
              .where((f) => f != 'new_year')
              .map(festivalLabel);
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => setState(() => _keep[i] = !_keep[i]),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _keep[i],
                      activeColor: Glow.gold,
                      checkColor: Glow.goldInk,
                      onChanged: (v) => setState(() => _keep[i] = v ?? false),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_s(m, 'name'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          Wrap(spacing: 6, runSpacing: 6, children: [
                            Pill(existing != null ? 'Update ${existing.name}' : 'New', gold: existing == null),
                            if (existing == null) Pill('${slice.label} · ${ringNames[ring]}'),
                            if (m['met_today'] == true) const Pill('Met today', gold: true),
                            if (m['lost'] == true) const Pill('Lost touch'),
                            if (_s(m, 'birthday').isNotEmpty) Pill('Birthday ${_s(m, 'birthday')}'),
                            for (final f in fests) Pill(f),
                          ]),
                          for (final k in const ['relation', 'story', 'to_tell', 'give', 'needs', 'chance'])
                            if (_s(m, k).isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text.rich(TextSpan(children: [
                                  TextSpan(
                                    text: '${const {'relation': 'Who', 'story': 'Story', 'to_tell': 'Tell them', 'give': 'Give', 'needs': 'Needs', 'chance': 'Chance to help'}[k]}  ',
                                    style: const TextStyle(color: Glow.mist, fontSize: 12),
                                  ),
                                  TextSpan(text: _s(m, k), style: const TextStyle(color: Glow.haze, height: 1.4)),
                                ])),
                              ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      bottomSheet: Container(
        color: Glow.bg,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _saving || count == 0 ? null : _save,
            child: Text(_saving ? 'Saving' : 'Save $count'),
          ),
        ),
      ),
    );
  }
}
