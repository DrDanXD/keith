// Occasions: birthdays and the festivals each person celebrates.
// Rule: a festival is only on someone's list if you said they celebrate it.
// Butterflies never guesses from a name or an ethnicity.

import '../models/person.dart';

class Festival {
  const Festival(this.id, this.label);
  final String id;
  final String label;
}

const festivals = <Festival>[
  Festival('new_year', 'New Year'),
  Festival('christmas', 'Christmas'),
  Festival('easter', 'Easter'),
  Festival('thanksgiving', 'Thanksgiving (US)'),
  Festival('diwali', 'Diwali'),
  Festival('holi', 'Holi'),
  Festival('pongal', 'Pongal'),
  Festival('onam', 'Onam'),
  Festival('eid_al_fitr', 'Eid al Fitr'),
  Festival('eid_al_adha', 'Eid al Adha'),
  Festival('lunar_new_year', 'Lunar New Year'),
  Festival('hanukkah', 'Hanukkah'),
];

String festivalLabel(String id) =>
    festivals.firstWhere((f) => f.id == id, orElse: () => Festival(id, id)).label;

/// Lunar and lunisolar festivals move every year. These dates come from
/// public calendars (see README). Moon sighted dates (Eid) can shift by a day.
/// Add next years here when they are announced.
const _fixedDates = <String, List<String>>{
  'lunar_new_year': ['2026-02-17', '2027-02-06', '2028-01-26'],
  'hanukkah': ['2026-12-04', '2027-12-24', '2028-12-12'],
  'diwali': ['2026-11-08', '2027-10-29'],
  'holi': ['2026-03-04', '2027-03-22'],
  'pongal': ['2026-01-14', '2027-01-15'],
  'eid_al_fitr': ['2026-03-20', '2027-03-10'],
  'eid_al_adha': ['2026-05-27', '2027-05-16'],
  'onam': [],
};

DateTime _easter(int y) {
  // Anonymous Gregorian algorithm.
  final a = y % 19, b = y ~/ 100, c = y % 100, d = b ~/ 4, e = b % 4;
  final f = (b + 8) ~/ 25, g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4, k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31;
  final day = ((h + l - 7 * m + 114) % 31) + 1;
  return DateTime(y, month, day);
}

DateTime _thanksgiving(int y) {
  var d = DateTime(y, 11, 1);
  while (d.weekday != DateTime.thursday) {
    d = d.add(const Duration(days: 1));
  }
  return d.add(const Duration(days: 21));
}

/// All dates this festival falls on in the given year.
List<DateTime> festivalDates(String id, int year) {
  switch (id) {
    case 'new_year':
      return [DateTime(year, 1, 1)];
    case 'christmas':
      return [DateTime(year, 12, 25)];
    case 'easter':
      return [_easter(year)];
    case 'thanksgiving':
      return [_thanksgiving(year)];
  }
  return (_fixedDates[id] ?? const [])
      .map(DateTime.parse)
      .where((d) => d.year == year)
      .toList();
}

class Occasion {
  Occasion(this.person, this.date, this.label, this.isBirthday);
  final Person person;
  final DateTime date;
  final String label;
  final bool isBirthday;

  int get daysAway {
    final now = DateTime.now();
    return DateTime(date.year, date.month, date.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  }
}

DateTime? _birthdayIn(String? b, int year) {
  if (b == null) return null;
  final parts = b.trim().split('-');
  if (parts.length < 2) return null;
  final mm = int.tryParse(parts[parts.length - 2]);
  final dd = int.tryParse(parts[parts.length - 1]);
  if (mm == null || dd == null || mm < 1 || mm > 12 || dd < 1 || dd > 31) return null;
  return DateTime(year, mm, dd);
}

/// Birthdays and festivals for everyone, from [from] for [days] days.
List<Occasion> upcomingOccasions(List<Person> people, {DateTime? from, int days = 7}) {
  final start = from ?? DateTime.now();
  final s = DateTime(start.year, start.month, start.day);
  final e = s.add(Duration(days: days));
  bool inside(DateTime d) => !d.isBefore(s) && d.isBefore(e);

  final out = <Occasion>[];
  for (final p in people) {
    if (p.lost) continue;
    for (final y in {s.year, e.year}) {
      final b = _birthdayIn(p.birthday, y);
      if (b != null && inside(b)) out.add(Occasion(p, b, 'Birthday', true));
      for (final f in p.celebrates) {
        for (final d in festivalDates(f, y)) {
          if (inside(d)) out.add(Occasion(p, d, festivalLabel(f), false));
        }
      }
    }
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}
