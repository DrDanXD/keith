import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/person.dart';
import '../services/reminders.dart';
import 'demo.dart';
import 'repo.dart';

/// The one list of people (and goals) the whole app shares.
class Store extends ChangeNotifier {
  Store._();
  static final instance = Store._();

  List<Person> people = [];
  List<Goal> goals = [];
  Suggestions? ideas;
  bool thinking = false;
  bool loading = false;
  String? error;

  /// "What I'm up to right now". Used in life-update drafts for mentors.
  String aboutMe = '';

  bool _demoLoaded = false;
  bool get demo => Repo.demo;

  /// Demo mode swaps in made-up people. Your real list is untouched and comes back when it is off.
  Future<void> setDemo(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('demo', on);
    Repo.demo = on;
    _demoLoaded = false;
    ideas = null;
    await load();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      Repo.demo = prefs.getBool('demo') ?? false;
      if (Repo.demo) {
        if (!_demoLoaded) {
          people = demoPeople();
          goals = demoGoals();
          aboutMe = demoAbout;
          _demoLoaded = true;
        }
        // Demo still gets real reminders, so you can see how they feel.
        await Reminders.instance.reschedule(people);
        loading = false;
        notifyListeners();
        return;
      }
      aboutMe = prefs.getString('about_me') ?? '';
      final results = await Future.wait([Repo.people(), Repo.goals()]);
      people = results[0] as List<Person>;
      goals = results[1] as List<Goal>;
      await Reminders.instance.reschedule(people);
    } catch (e) {
      error = e.toString();
    }
    loading = false;
    notifyListeners();
  }

  Future<void> setAboutMe(String v) async {
    aboutMe = v.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('about_me', aboutMe);
    notifyListeners();
  }

  /// Asks Claude for intros, chances and goal helpers.
  Future<void> think() async {
    thinking = true;
    notifyListeners();
    try {
      ideas = await Repo.suggest();
    } finally {
      thinking = false;
      notifyListeners();
    }
  }

  /// Puts anyone with a city but no spot onto the Earth.
  Future<int> locate() async {
    if (demo) return 0;
    final n = await Repo.locate();
    if (n > 0) await load();
    return n;
  }

  Person? byId(String? id) {
    if (id == null) return null;
    for (final p in people) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<Person> get due => people.where((p) => p.isDue).toList()..sort((a, b) => b.urgency.compareTo(a.urgency));
  List<Person> get followUps => people.where((p) => p.needsFollowUp).toList();
  List<Person> get building => people.where((p) => p.needsModes && !p.needsFollowUp).toList()
    ..sort((a, b) => a.modes.length.compareTo(b.modes.length));
  List<Person> get board => people.where((p) => p.board).toList();

  void clear() {
    people = [];
    goals = [];
    ideas = null;
    notifyListeners();
  }
}
