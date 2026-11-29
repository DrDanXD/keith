import 'package:flutter/material.dart';

import '../data/festivals.dart';
import '../data/repo.dart';
import '../data/roles.dart';
import '../data/store.dart';
import '../models/person.dart';
import '../theme.dart';
import '../widgets.dart';

/// Add or edit one person. Also shows their history.
class PersonEditScreen extends StatefulWidget {
  const PersonEditScreen({super.key, this.person});
  final Person? person;
  @override
  State<PersonEditScreen> createState() => _PersonEditScreenState();
}

class _PersonEditScreenState extends State<PersonEditScreen> {
  late final Person _p;
  late final _name = TextEditingController(text: _p.name);
  late final _relation = TextEditingController(text: _p.relation);
  late final _city = TextEditingController(text: _p.city);
  late final _story = TextEditingController(text: _p.story);
  late final _toTell = TextEditingController(text: _p.toTell);
  late final _give = TextEditingController(text: _p.give);
  late final _contact = TextEditingController(text: _p.contact);
  late final _birthday = TextEditingController(text: _p.birthday ?? '');
  late final _needs = TextEditingController(text: _p.needs);
  late final _chance = TextEditingController(text: _p.chance);
  late final _side = TextEditingController(text: _p.treeNote);
  String _oldCity = '';
  List<Map<String, dynamic>> _history = [];
  bool _saving = false;

  bool get _isNew => widget.person == null;

  @override
  void initState() {
    super.initState();
    final src = widget.person;
    // Work on a copy so Cancel leaves the original untouched.
    _p = src == null ? Person(name: '') : Person.fromMap({...src.toMap(), 'id': src.id});
    _oldCity = _p.city;
    if (!_isNew) {
      Repo.interactions(_p.id!).then((h) {
        if (mounted) setState(() => _history = h);
      }).catchError((_) {});
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      toast(context, 'Give them a name.');
      return;
    }
    final b = _birthday.text.trim();
    if (b.isNotEmpty && !RegExp(r'^(\d{4}-)?\d{2}-\d{2}$').hasMatch(b)) {
      toast(context, 'Birthday like 03-21 or 1998-03-21.');
      return;
    }
    setState(() => _saving = true);
    _p
      ..name = _name.text.trim()
      ..relation = _relation.text.trim()
      ..city = _city.text.trim()
      ..story = _story.text.trim()
      ..toTell = _toTell.text.trim()
      ..give = _give.text.trim()
      ..contact = _contact.text.trim()
      ..needs = _needs.text.trim()
      ..chance = _chance.text.trim()
      ..treeNote = _side.text.trim()
      ..birthday = b.isEmpty ? null : b;
    final moved = _p.city.trim().toLowerCase() != _oldCity.trim().toLowerCase();
    if (moved) {
      _p
        ..lat = null
        ..lng = null;
    }
    try {
      await Repo.save(_p);
      await Store.instance.load();
      // A new city gets a new spot on the Earth.
      if (moved && _p.city.isNotEmpty) Store.instance.locate().catchError((_) => 0);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        toast(context, 'Could not save: $e');
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _delete() async {
    final ok = await confirm(context, 'Delete ${_p.name}?', 'This removes them and their history. You cannot undo it.');
    if (!ok) return;
    await Repo.delete(_p.id!);
    await Store.instance.load();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _logMet() async {
    await Repo.logTouch(_p.id!, kind: 'met');
    await Store.instance.load();
    final h = await Repo.interactions(_p.id!);
    if (mounted) {
      setState(() {
        _history = h;
        _p.lastContact = DateTime.now();
      });
      toast(context, 'Logged today.');
    }
  }

  Widget _field(TextEditingController c, String label, {int lines = 1, TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          minLines: lines,
          maxLines: lines == 1 ? 1 : 8,
          keyboardType: type,
          decoration: InputDecoration(labelText: label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'New person' : _p.name),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline_rounded, color: Glow.danger),
              onPressed: _delete,
            ),
          TextButton(onPressed: _saving ? null : _save, child: const Text('Save')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          if (!_isNew) ...[
            Row(children: [
              Expanded(
                child: Text('Last talked ${agoText(_p.daysSince)}', style: const TextStyle(color: Glow.mist)),
              ),
              OutlinedButton(onPressed: _logMet, child: const Text('Met today')),
            ]),
            const SizedBox(height: 16),
          ],
          _field(_name, 'Name'),
          _field(_relation, 'Who they are to you'),
          _field(_city, 'City'),
          const Label('Slice'),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in slices)
              ChoiceChip(
                label: Text(s.label),
                selected: _p.slice == s.id,
                showCheckmark: false,
                onSelected: (_) => setState(() => _p.slice = s.id),
              ),
          ]),
          const SizedBox(height: 16),
          const Label('How often to ping'),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              for (final r in ringShort.entries) ButtonSegment(value: r.key, label: Text(r.value)),
            ],
            selected: {_p.ring},
            onSelectionChanged: (v) => setState(() => _p.ring = v.first),
          ),
          const SizedBox(height: 4),
          Text(
            const {
              0: 'Inner circle. You talk naturally. Birthdays only, no reminders.',
              1: 'Every month. Mentors and people you are building with.',
              2: 'Every 3 months. People you know well.',
              3: 'Once a year. Acquaintances.',
            }[_p.ring]!,
            style: const TextStyle(color: Glow.dim, fontSize: 12),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: Glow.gold,
            title: const Text('Pin as my #1'),
            value: _p.pinned,
            onChanged: (v) => setState(() => _p.pinned = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: Glow.gold,
            title: const Text('In my lifeline (has my back)'),
            value: _p.board,
            onChanged: (v) => setState(() => _p.board = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: Glow.gold,
            title: const Text('Lost touch'),
            subtitle: const Text('No reminders until you turn this off', style: TextStyle(color: Glow.mist)),
            value: _p.lost,
            onChanged: (v) => setState(() => _p.lost = v),
          ),
          const SizedBox(height: 8),
          const Label('Roles they play for you'),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in roleLabels.entries)
              FilterChip(
                label: Text(e.value),
                selected: _p.roles.contains(e.key),
                onSelected: (on) => setState(() => _p.roles = on ? [..._p.roles, e.key] : _p.roles.where((r) => r != e.key).toList()),
              ),
          ]),
          const SizedBox(height: 12),
          _field(_story, 'Their story with you', lines: 3),
          _field(_toTell, 'Tell them next time', lines: 2),
          _field(_give, 'What I can give them', lines: 2),
          _field(_needs, 'What they are looking for', lines: 2),
          _field(_chance, 'Health, wealth or kids: a chance to help', lines: 2),
          _field(_contact, 'Phone for WhatsApp (with country code)', type: TextInputType.phone),
          _field(_birthday, 'Birthday (MM-DD)', type: TextInputType.datetime),
          if (_p.slice == 'family') ...[
            const Label('Family tree'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              initialValue: Store.instance.byId(_p.parentId) == null ? null : _p.parentId,
              isExpanded: true,
              dropdownColor: Glow.bg2,
              decoration: const InputDecoration(labelText: 'Their parent in the tree'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Top of the tree')),
                for (final f in Store.instance.people.where((x) => x.slice == 'family' && x.id != _p.id))
                  DropdownMenuItem<String?>(value: f.id, child: Text(f.name)),
              ],
              onChanged: (v) => setState(() => _p.parentId = v),
            ),
            const SizedBox(height: 12),
            _field(_side, "Side (e.g. Amma's side, Dad's side)"),
          ],
          const Label('They celebrate'),
          const SizedBox(height: 4),
          const Text('Only add what they told you. Never guess.', style: TextStyle(color: Glow.dim, fontSize: 12)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final f in festivals)
              FilterChip(
                label: Text(f.label),
                selected: _p.celebrates.contains(f.id),
                showCheckmark: false,
                onSelected: (on) => setState(() {
                  on ? _p.celebrates.add(f.id) : _p.celebrates.remove(f.id);
                }),
              ),
          ]),
          if (_history.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Label('History'),
            const SizedBox(height: 8),
            for (final h in _history)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${h['date']}  ${h['kind']}${(h['note'] ?? '').toString().isEmpty ? '' : ' · ${h['note']}'}',
                  style: const TextStyle(color: Glow.haze, fontSize: 13, height: 1.4),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
