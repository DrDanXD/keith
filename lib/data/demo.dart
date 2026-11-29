import '../models/person.dart';

/// Made-up people for screen recordings and showing the app.
/// Phone numbers use the 555-01xx range, which is reserved for fiction.
const demoAbout = 'Final semester of my master’s. Building a small prevention app and preparing for healthcare consulting.';

List<Person> demoPeople() {
  DateTime? ago(int? n) => n == null ? null : DateTime.now().subtract(Duration(days: n));
  String inDays(int n) {
    final d = DateTime.now().add(Duration(days: n));
    return '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Person p(String id, String name, String slice, int ring, String city, double lat, double lng, int? last, List<String> roles,
          String relation, String story,
          {bool board = false, bool pinned = false, String toTell = '', String give = '', String needs = '', String contact = '',
          String? birthday, DateTime? created, List<String>? modes}) =>
      Person(
        id: id,
        name: name,
        slice: slice,
        ring: ring,
        city: city,
        lat: lat,
        lng: lng,
        lastContact: ago(last),
        roles: roles,
        relation: relation,
        story: story,
        board: board,
        pinned: pinned,
        toTell: toTell,
        give: give,
        needs: needs,
        contact: contact,
        birthday: birthday,
        createdAt: created ?? DateTime.now().subtract(const Duration(days: 400)),
        modes: modes ?? (last != null ? ['text'] : []),
      );

  return [
    p('d01', 'Meera Raman', 'mentors', 1, 'Boston', 42.36, -71.06, 41, ['mentor'], 'Health policy professor. My first real mentor in the US',
        'Told me to stop applying everywhere and pick one problem in healthcare.',
        board: true, toTell: 'I picked my problem: preventive care for busy professionals', contact: '+1 555 0100 101'),
    p('d02', 'Daniel Okafor', 'industry', 1, 'Baltimore', 39.29, -76.61, 35, ['investor', 'connector'], 'Angel investor in health tech',
        'Met at a founder breakfast. Invests in prevention startups.',
        needs: 'Good student founders to meet', give: 'Intro to two Carey founders', contact: '+1 555 0100 102'),
    p('d03', 'Dr. Leah Brennan', 'industry', 2, 'Baltimore', 39.30, -76.59, 95, ['doctor'], 'Runs a longevity clinic',
        'Spent an hour showing me how her clinic tracks members.', needs: 'Help analysing member retention data'),
    p('d04', 'Arjun Nair', 'builders', 1, 'Bangalore', 12.97, 77.59, 10, ['founder', 'peer'], 'Building a health AI startup',
        'We lived in the same startup house for seven months.', toTell: 'Congratulate him on the pre-seed'),
    p('d05', 'Sofia Marquez', 'industry', 2, 'New York', 40.71, -74.0, 1, ['media'], 'Health tech reporter',
        'Met yesterday at a panel on AI in clinics. Wants student founders for a story.',
        contact: '+1 555 0100 105', created: DateTime.now().subtract(const Duration(days: 1)), modes: ['met']),
    p('d06', 'Tom Whitaker', 'friends', 3, 'Baltimore', 39.28, -76.60, 200, ['connector'], 'Owns the cafe near campus',
        'Knows every founder in Fells Point. Hosts a monthly breakfast.'),
    p('d07', 'Priya Shankar', 'childhood', 0, 'Chennai', 13.08, 80.27, 3, ['peer'], 'Best friend since school', 'Talk every week.',
        pinned: true, birthday: inDays(2)),
    p('d08', 'Amma', 'family', 0, 'Coimbatore', 11.0, 76.96, 1, [], 'Mom', ''),
    p('d09', 'Hannah Cho', 'colleagues', 1, 'Boston', 42.35, -71.07, 60, ['industry'], 'Consultant at a healthcare strategy firm',
        'Did a coffee chat. Offered to do a mock case with me.', toTell: 'I finished 20 cases since we spoke', contact: '+1 555 0100 109'),
    p('d10', 'Marcus Bell', 'industry', 3, 'Washington', 38.9, -77.04, 300, ['lawyer'], 'Healthcare lawyer',
        'Spoke at a law school event on AI and patient data.'),
    p('d11', 'Elena Rossi', 'industry', 3, 'Annapolis', 38.98, -76.49, null, ['politics'], 'Works for a state delegate on health bills',
        'Met once at a policy talk.'),
    p('d12', 'Dr. Kavya Iyer', 'industry', 2, 'Baltimore', 39.31, -76.62, 20, ['pet'], 'Veterinarian',
        'Her clinic is drowning in reminder calls.', needs: 'A simple way to remind pet owners about checkups'),
    p('d13', 'Sam Lee', 'friends', 2, 'Baltimore', 39.29, -76.61, 5, ['peer'], 'Classmate', 'Study partner for cases.'),
    p('d14', 'Noah Fischer', 'friends', 2, 'London', 51.5, -0.12, 120, ['peer'], 'Former roommate', 'Now at a fintech in London.'),
    p('d15', 'Grace Adeyemi', 'industry', 3, 'New York', 40.72, -74.0, 150, ['connector'], 'Healthcare headhunter',
        'Places strategy people at health systems.'),
    p('d16', 'Ravi Menon', 'mentors', 1, 'Bangalore', 12.95, 77.6, 70, ['mentor', 'founder'], 'Founder who hired me for my first internship',
        'Taught me to talk to customers before building.', board: true),
  ];
}

List<Goal> demoGoals() => [
      Goal(id: 'dg1', horizon: '1y', text: 'Land a healthcare strategy role in Boston', personIds: ['d09', 'd01']),
      Goal(id: 'dg2', horizon: '3y', text: 'Start a prevention company', personIds: ['d02', 'd03']),
    ];
