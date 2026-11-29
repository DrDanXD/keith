import 'dart:ui' show Color;

class Slice {
  const Slice(this.id, this.label, this.personal, this.color);
  final String id;
  final String label;
  final bool personal;
  final Color color;
}

const slices = <Slice>[
  Slice('family', 'Family', true, Color(0xFFFF8A3D)),
  Slice('childhood', 'Childhood', true, Color(0xFFFFD23F)),
  Slice('friends', 'Friends', true, Color(0xFFFF4F9A)),
  Slice('love', 'Love', true, Color(0xFFFF3B5C)),
  Slice('mentors', 'Mentors', false, Color(0xFFA66BFF)),
  Slice('colleagues', 'Bosses & Colleagues', false, Color(0xFF3D9BFF)),
  Slice('builders', 'Builders', false, Color(0xFF1FD1B2)),
  Slice('industry', 'Industry', false, Color(0xFF7DDC4A)),
];

Slice sliceOf(String id) => slices.firstWhere((s) => s.id == id, orElse: () => slices[2]);

/// Rings follow Keith Ferrazzi's ratings (Never Eat Alone, ch. 20):
/// close friends you talk to naturally are not on a ping list at all,
/// 1s get a monthly ping, 2s quarterly, 3s at least once a year.
const ringNames = {0: 'Inner circle', 1: 'Monthly', 2: 'Quarterly', 3: 'Yearly'};
const ringShort = {0: 'Inner', 1: 'Monthly', 2: 'Quarterly', 3: 'Yearly'};

/// Days between pings. Inner circle has none.
const ringCadence = {1: 30, 2: 90, 3: 365};

/// The three-modes rule (ch. 20): a new contact needs a message, a call
/// and a face-to-face meeting before they really know you.
const modeNames = {'text': 'Message', 'call': 'Call', 'met': 'Met'};

class Person {
  Person({
    this.id,
    required this.name,
    this.slice = 'friends',
    this.ring = 2,
    this.pinned = false,
    this.city = '',
    this.relation = '',
    this.story = '',
    this.toTell = '',
    this.give = '',
    this.contact = '',
    this.birthday,
    List<String>? celebrates,
    this.lastContact,
    this.snoozeUntil,
    this.lost = false,
    this.lat,
    this.lng,
    List<String>? modes,
    this.board = false,
    this.needs = '',
    this.chance = '',
    this.parentId,
    this.treeNote = '',
    this.createdAt,
    List<String>? roles,
  })  : celebrates = celebrates ?? ['new_year'],
        modes = modes ?? [],
        roles = roles ?? [];

  String? id;
  String name;
  String slice;
  int ring;
  bool pinned;
  String city;
  String relation;
  String story;
  String toTell;
  String give;
  String contact;
  String? birthday; // 'MM-DD' or 'YYYY-MM-DD'
  List<String> celebrates;
  DateTime? lastContact;
  DateTime? snoozeUntil;
  bool lost;
  double? lat;
  double? lng;
  List<String> modes;
  bool board;
  String needs;
  String chance;
  String? parentId;
  String treeNote;
  DateTime? createdAt;

  /// Roles they play for you (the power map): mentor, investor, doctor, pet,
  /// industry, founder, lawyer, politics, media, connector, peer.
  List<String> roles;

  bool get isProfessional => !sliceOf(slice).personal;
  Color get color => sliceOf(slice).color;
  bool get onMap => lat != null && lng != null;

  static DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
  static double? _num(dynamic v) => v == null ? null : (v as num).toDouble();
  static String? _ymd(DateTime? d) =>
      d == null ? null : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  factory Person.fromMap(Map<String, dynamic> m) => Person(
        id: m['id'] as String?,
        name: (m['name'] ?? '') as String,
        slice: (m['slice'] ?? 'friends') as String,
        ring: ((m['ring'] as num?)?.toInt() ?? 2).clamp(0, 3).toInt(),
        pinned: m['pinned'] == true,
        city: (m['city'] ?? '') as String,
        relation: (m['relation'] ?? '') as String,
        story: (m['story'] ?? '') as String,
        toTell: (m['to_tell'] ?? '') as String,
        give: (m['give'] ?? '') as String,
        contact: (m['contact'] ?? '') as String,
        birthday: m['birthday'] as String?,
        celebrates: ((m['celebrates'] as List?) ?? const ['new_year']).map((e) => e.toString()).toList(),
        lastContact: _date(m['last_contact']),
        snoozeUntil: _date(m['snooze_until']),
        lost: m['lost'] == true,
        lat: _num(m['lat']),
        lng: _num(m['lng']),
        modes: ((m['modes'] as List?) ?? const []).map((e) => e.toString()).toList(),
        board: m['board'] == true,
        needs: (m['needs'] ?? '') as String,
        chance: (m['chance'] ?? '') as String,
        parentId: m['parent_id'] as String?,
        treeNote: (m['tree_note'] ?? '') as String,
        createdAt: _date(m['created_at']),
        roles: ((m['roles'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'slice': slice,
        'ring': ring,
        'pinned': pinned,
        'city': city,
        'relation': relation,
        'story': story,
        'to_tell': toTell,
        'give': give,
        'contact': contact,
        'birthday': (birthday == null || birthday!.trim().isEmpty) ? null : birthday!.trim(),
        'celebrates': celebrates,
        'last_contact': _ymd(lastContact),
        'snooze_until': _ymd(snoozeUntil),
        'lost': lost,
        'lat': lat,
        'lng': lng,
        'modes': modes,
        'board': board,
        'needs': needs,
        'chance': chance,
        'parent_id': parentId,
        'tree_note': treeNote,
        'roles': roles,
      };

  /// Days since we last talked, or null if never logged.
  int? get daysSince {
    if (lastContact == null) return null;
    final today = DateTime.now();
    return DateTime(today.year, today.month, today.day)
        .difference(DateTime(lastContact!.year, lastContact!.month, lastContact!.day))
        .inDays;
  }

  /// Days between pings, or null for the inner circle.
  int? get cadence => ringCadence[ring];

  bool get isDue {
    if (lost || cadence == null) return false;
    final now = DateTime.now();
    if (snoozeUntil != null && snoozeUntil!.isAfter(now)) return false;
    final d = daysSince;
    return d == null || d >= cadence!;
  }

  /// Still building recognition: fewer than three modes done (ch. 20).
  /// Only for people you met in the last 60 days.
  bool get needsModes {
    if (lost || ring == 0 || modes.length >= 3 || createdAt == null) return false;
    final d = daysSince;
    return d != null && d <= 60 && DateTime.now().difference(createdAt!).inDays <= 60;
  }

  /// Met in the last two days and no follow-up logged yet (ch. 13).
  bool get needsFollowUp {
    if (lost || createdAt == null || modes.contains('text')) return false;
    final d = daysSince;
    return d != null && d <= 1 && DateTime.now().difference(createdAt!).inHours < 48;
  }

  /// Higher means more urgent.
  double get urgency {
    final c = cadence ?? 90;
    final d = daysSince ?? c * 2;
    return (d - c) / c + (4 - ring) * 0.5 + (pinned ? 3 : 0) + (board ? 1 : 0) + (toTell.isNotEmpty ? 0.5 : 0);
  }

  String get warmth {
    if (lost) return 'lost';
    if (cadence == null) return 'warm';
    final d = daysSince;
    if (d == null) return 'cold';
    if (d < cadence!) return 'warm';
    if (d < cadence! * 2) return 'cooling';
    return 'cold';
  }

  String get initials {
    final parts = name.replaceAll(RegExp(r'\(.*?\)'), '').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2);
    return parts.map((w) => w[0].toUpperCase()).join();
  }

  String get firstName => name.replaceAll(RegExp(r'\(.*?\)'), '').trim().split(' ').first;
}

class Goal {
  Goal({this.id, required this.horizon, required this.text, this.done = false, List<String>? personIds})
      : personIds = personIds ?? [];
  String? id;
  String horizon; // '90d', '1y', '3y'
  String text;
  bool done;
  List<String> personIds;

  factory Goal.fromMap(Map<String, dynamic> m) => Goal(
        id: m['id'] as String?,
        horizon: (m['horizon'] ?? '90d') as String,
        text: (m['text'] ?? '') as String,
        done: m['done'] == true,
        personIds: ((m['person_ids'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );

  Map<String, dynamic> toMap() => {'horizon': horizon, 'text': text, 'done': done, 'person_ids': personIds};
}

const horizonNames = {'90d': '90 days', '1y': '1 year', '3y': '3 years'};

String agoText(int? days) {
  if (days == null) return 'never logged';
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 60) return '$days days ago';
  if (days < 730) return '${(days / 30).round()} months ago';
  return '${(days / 365).round()} years ago';
}
