import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/person.dart';
import 'store.dart';

SupabaseClient get _db => Supabase.instance.client;

String _today() {
  final d = DateTime.now();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// Every read and write to your Supabase database goes through here.
/// Row Level Security on the server makes sure you only see your own rows.
class Repo {
  /// Demo mode: made-up people for recordings. Nothing is read from or written to the server.
  static bool demo = false;

  static void _demoTouch(String id, String kind) {
    final p = Store.instance.byId(id);
    if (p == null) return;
    p.lastContact = DateTime.now();
    p.snoozeUntil = null;
    if (kind == 'followup' || kind == 'ping' || kind == 'text') {
      if (!p.modes.contains('text')) p.modes = [...p.modes, 'text'];
    }
  }

  static Future<List<Person>> people() async {
    final rows = await _db.from('people').select().order('name');
    return rows.map(Person.fromMap).toList();
  }

  static Future<Person> save(Person p) async {
    if (demo) {
      p.id ??= 'demo${DateTime.now().microsecondsSinceEpoch}';
      if (Store.instance.byId(p.id) == null) Store.instance.people.add(p);
      return p;
    }
    final Map<String, dynamic> row;
    if (p.id == null) {
      row = await _db.from('people').insert(p.toMap()).select().single();
    } else {
      row = await _db.from('people').update(p.toMap()).eq('id', p.id!).select().single();
    }
    return Person.fromMap(row);
  }

  static Future<void> delete(String id) async {
    if (demo) {
      Store.instance.people.removeWhere((p) => p.id == id);
      return;
    }
    await _db.from('people').delete().eq('id', id);
  }

  /// Logs that you met or pinged someone, and resets their clock.
  static Future<void> logTouch(String personId, {String kind = 'met', String note = ''}) async {
    if (demo) {
      _demoTouch(personId, kind);
      return;
    }
    await _db.from('interactions').insert({'person_id': personId, 'kind': kind, 'note': note, 'date': _today()});
    await _db.from('people').update({'last_contact': _today(), 'snooze_until': null}).eq('id', personId);
  }

  /// Marks one of the three modes (text, call, met) as done.
  static Future<void> addMode(Person p, String mode) async {
    if (p.modes.contains(mode)) return;
    p.modes = [...p.modes, mode];
    if (demo) return;
    await _db.from('people').update({'modes': p.modes}).eq('id', p.id!);
  }

  static Future<void> snooze(String personId, int days) async {
    final d = DateTime.now().add(Duration(days: days));
    if (demo) {
      Store.instance.byId(personId)?.snoozeUntil = d;
      return;
    }
    final ymd = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    await _db.from('people').update({'snooze_until': ymd}).eq('id', personId);
  }

  static Future<List<Map<String, dynamic>>> interactions(String personId) async {
    if (demo) return [];
    return await _db
        .from('interactions')
        .select()
        .eq('person_id', personId)
        .order('date', ascending: false)
        .limit(50);
  }

  static Future<void> saveDump(String text) async {
    if (demo) return;
    await _db.from('dumps').insert({'text': text, 'sorted': true});
  }

  // ---------- Networking Action Plan ----------

  static Future<List<Goal>> goals() async {
    final rows = await _db.from('goals').select().order('created_at');
    return rows.map(Goal.fromMap).toList();
  }

  static Future<void> saveGoal(Goal g) async {
    if (demo) {
      g.id ??= 'demog${DateTime.now().microsecondsSinceEpoch}';
      if (!Store.instance.goals.contains(g)) Store.instance.goals.add(g);
      return;
    }
    if (g.id == null) {
      await _db.from('goals').insert(g.toMap());
    } else {
      await _db.from('goals').update(g.toMap()).eq('id', g.id!);
    }
  }

  static Future<void> deleteGoal(String id) async {
    if (demo) {
      Store.instance.goals.removeWhere((g) => g.id == id);
      return;
    }
    await _db.from('goals').delete().eq('id', id);
  }

  // ---------- Claude, through your Edge Functions ----------

  static Future<dynamic> _invoke(String name, [Map<String, dynamic>? body]) async {
    try {
      final res = await _db.functions.invoke(name, body: body);
      final data = res.data;
      if (data is Map && data['error'] != null) throw ClaudeError(data['error'].toString());
      return data;
    } on FunctionException catch (e) {
      final d = e.details;
      throw ClaudeError(d is Map && d['error'] != null ? d['error'].toString() : 'Server error ${e.status}');
    }
  }

  /// Sends what you said to Claude. Returns proposed people. Saves nothing.
  static Future<List<Map<String, dynamic>>> extract(String text) async {
    final data = await _invoke('extract', {'text': text});
    final list = (data is Map ? data['people'] : null) as List? ?? const [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static Map<String, dynamic> _brief(Person p) => {
        'name': p.name,
        'relation': p.relation,
        'story': p.story,
        'to_tell': p.toTell,
        'give': p.give,
        'needs': p.needs,
        'city': p.city,
        'last_contact': p.lastContact?.toIso8601String().substring(0, 10),
      };

  /// Asks Claude for a short message to send this person.
  /// kind: ping, occasion, followup, update, intro (with [other]).
  static Future<String> draft(Person p, {String kind = 'ping', String? occasion, String? aboutMe, Person? other}) async {
    final data = await _invoke('draft', {
      'person': _brief(p),
      'kind': occasion != null && kind == 'ping' ? 'occasion' : kind,
      if (occasion != null) 'occasion': occasion,
      if (aboutMe != null && aboutMe.trim().isNotEmpty) 'aboutMe': aboutMe.trim(),
      if (other != null) 'other': _brief(other),
    });
    return (data is Map ? data['text'] : null)?.toString() ?? '';
  }

  /// Claude gives everyone with a city a spot on the Earth. Returns how many.
  static Future<int> locate() async {
    final data = await _invoke('locate');
    return (data is Map ? (data['updated'] as num?)?.toInt() : null) ?? 0;
  }

  /// Latitude and longitude of one place, or null.
  static Future<(double, double)?> locateCity(String city) async {
    final data = await _invoke('locate', {'city': city});
    if (data is! Map || data['lat'] == null || data['lng'] == null) return null;
    return ((data['lat'] as num).toDouble(), (data['lng'] as num).toDouble());
  }

  /// Claude looks for intros, health/wealth/children chances and goal helpers.
  static Future<Suggestions> suggest() async {
    final data = await _invoke('suggest');
    return Suggestions.fromMap(data is Map ? Map<String, dynamic>.from(data) : const {});
  }

  /// "Ask Butterflies": Claude answers about your own network. [messages] alternate user/assistant.
  static Future<String> chat(List<Map<String, String>> messages) async {
    final data = await _invoke('chat', {'messages': messages});
    return (data is Map ? data['text'] : null)?.toString() ?? '';
  }

  /// Claude tags everyone with the roles they play for you. Returns how many.
  static Future<int> tagRoles() async {
    if (demo) return 0;
    final data = await _invoke('tag');
    return (data is Map ? (data['tagged'] as num?)?.toInt() : null) ?? 0;
  }

  static Future<void> deleteAccount() async {
    if (demo) throw ClaudeError('Turn off demo mode first.');
    await _invoke('delete-account');
    await _db.auth.signOut();
  }

  /// Imports butterflies-people.json. Skips names you already have.
  /// Returns how many people were added.
  static Future<int> importJson(String raw) async {
    if (demo) throw ClaudeError('Turn off demo mode to import your people.');
    final decoded = jsonDecode(raw);
    final list = (decoded is Map ? decoded['people'] : decoded) as List;
    final existing = (await people()).map((p) => p.name.trim().toLowerCase()).toSet();
    var added = 0;
    for (final item in list) {
      final m = Map<String, dynamic>.from(item as Map);
      final name = (m['name'] ?? '').toString().trim();
      if (name.isEmpty || existing.contains(name.toLowerCase())) continue;
      // Version 1 files used the old rings (1 core, 2 close, 3 active, 4 wide).
      if ((decoded is Map ? decoded['version'] : 1) == 1 && m['ring'] is num) {
        m['ring'] = const {1: 1, 2: 1, 3: 2, 4: 3}[(m['ring'] as num).toInt()] ?? 2;
      }
      final p = Person.fromMap(m)..id = null;
      final saved = await save(p);
      final inter = (m['interactions'] as List?) ?? const [];
      if (inter.isNotEmpty) {
        await _db.from('interactions').insert([
          for (final i in inter)
            {
              'person_id': saved.id,
              'date': (i['date'] ?? _today()).toString().substring(0, 10),
              'kind': (i['kind'] ?? 'note').toString(),
              'note': (i['note'] ?? '').toString(),
            }
        ]);
      }
      existing.add(name.toLowerCase());
      added++;
    }
    return added;
  }
}

class ClaudeError implements Exception {
  ClaudeError(this.message);
  final String message;
  @override
  String toString() => message;
}

class Intro {
  Intro(this.aId, this.bId, this.why);
  final String aId, bId, why;
}

class Chance {
  Chance(this.personId, this.idea);
  final String personId, idea;
}

class GoalHelp {
  GoalHelp(this.goalId, this.personIds, this.why);
  final String goalId;
  final List<String> personIds;
  final String why;
}

class Suggestions {
  Suggestions(this.intros, this.chances, this.goalHelp);
  final List<Intro> intros;
  final List<Chance> chances;
  final List<GoalHelp> goalHelp;

  static List<Map<String, dynamic>> _list(dynamic v) =>
      ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  factory Suggestions.fromMap(Map<String, dynamic> m) => Suggestions(
        [for (final i in _list(m['intros'])) Intro('${i['a_id']}', '${i['b_id']}', '${i['why'] ?? ''}')],
        [for (final c in _list(m['chances'])) Chance('${c['person_id']}', '${c['idea'] ?? ''}')],
        [
          for (final g in _list(m['goal_help']))
            GoalHelp('${g['goal_id']}', ((g['person_ids'] as List?) ?? const []).map((e) => '$e').toList(), '${g['why'] ?? ''}')
        ],
      );
}
