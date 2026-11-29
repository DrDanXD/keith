import '../models/person.dart';

/// One kind of person Never Eat Alone says to build toward, set to the
/// user's goals (healthcare startup, pet startup, MBB in Boston, Forbes 30 Under 30).
class Role {
  const Role(this.id, this.short, this.label, this.target, this.why, this.where, this.giveFirst);
  final String id;
  final String short; // spoke label on the spider
  final String label;
  final int target; // aim for 2027
  final String why;
  final String where;
  final String giveFirst;
}

const roles = <Role>[
  Role('mentor', 'Mentors', 'Mentors & elders', 5,
      'Ferrazzi says find mentors and be one. They open doors in consulting and medicine.',
      'Carey faculty office hours. Alumni on the Paris trip. Ask every mentor to name one more.',
      'Send a short progress update with one thing you did because of their advice.'),
  Role('investor', 'Investors', 'Investors & angels', 6,
      'Your startups will need money. Build it before you need it. Meet angels now, not when you raise.',
      'Big Idea CONNECTpreneur Baltimore. JHU Technology Ventures events. TEDCO info sessions. Your Angel & Venture Investing class.',
      'Send them a founder from your Carey network worth meeting. Deal flow is the gift.'),
  Role('doctor', 'Doctors', 'Doctors & clinicians', 6,
      'A longevity company needs clinicians who vouch for it. They become advisors and first pilots.',
      'Hopkins Medicine public lectures and grand rounds. Longevity and lifestyle clinics in Baltimore.',
      'Offer help with data, a survey or an AI tool for their practice or research.'),
  Role('pet', 'Vets', 'Vets & pet industry', 3,
      'For the pet startup. Know three vets before you build anything.',
      'Maryland Veterinary Medical Association. Local animal hospitals. Pet shop owners in Canton and Fells Point.',
      'Ask what slows their clinic down and share what you learn from other vets.'),
  Role('industry', 'Insiders', 'Consulting & pharma insiders', 8,
      'Your road to MBB healthcare in Boston. Referrals come from people, not job portals.',
      'Carey alumni at McKinsey, Bain and BCG. Case competitions. Healthcare conferences in Boston.',
      'Share a sharp take on a healthcare story they care about. Introduce strong Carey candidates.'),
  Role('founder', 'Founders', 'Founders & builders', 8,
      'Founders a few steps ahead of you. They trade intros, hires and hard lessons.',
      'JHU Pava Center events. Technical.ly Baltimore meetups. Draper Startup House alumni.',
      'Do one useful analysis or intro for their startup with no ask attached.'),
  Role('lawyer', 'Lawyers', 'Lawyers & protectors', 3,
      'Your backup if something goes wrong: healthcare, immigration (OPT and O-1) and startup lawyers, plus an accountant.',
      'MSBA Health Law Section programs. University of Maryland Law health care events. Startup lawyer office hours.',
      'Refer founders you meet who need counsel.'),
  Role('politics', 'Politics', 'Politicians & policy', 3,
      'Healthcare is regulated. One delegate or public health official can open doors nobody else can.',
      'Maryland General Assembly in Annapolis, Jan 13 to Apr 12 2027. Baltimore City Council hearings. Bloomberg School policy talks.',
      'Offer a student and health tech view on a bill they are working on.'),
  Role('media', 'Media', 'Reporters & media', 4,
      'Forbes 30 Under 30 needs proof people can see. Reporters need good sources. Become one.',
      'Baltimore Business Journal, Technical.ly Baltimore, Baltimore Banner health reporters. Healthcare podcasts. Build in public on X.',
      'Be a source. Send a story lead or a data point in health AI before you ever pitch yourself.'),
  Role('connector', 'Connectors', 'Super-connectors & elite', 6,
      'Ferrazzi\'s super-connectors: restaurateurs, headhunters, fundraisers, PR people. One is worth a hundred contacts.',
      'Charity galas and fundraisers. Healthcare headhunters. A restaurant owner who knows your name.',
      'Bring good people to their table, event or restaurant. Connectors love connectors.'),
];

const roleLabels = <String, String>{
  for (final r in roles) r.id: r.label,
  'peer': 'Students & peers',
};

/// Roles a person counts for. Untagged people fall back on their circle.
List<String> rolesOf(Person p) {
  if (p.roles.isNotEmpty) return p.roles;
  return const {'mentors': ['mentor'], 'builders': ['founder'], 'industry': ['industry']}[p.slice] ?? const [];
}
