import 'package:flutter/material.dart';

import '../data/store.dart';
import '../services/reminders.dart';
import '../theme.dart';
import '../widgets.dart';
import 'contact_deck.dart';
import 'family_tree.dart';
import 'insights.dart';
import 'people.dart';
import 'settings.dart';
import 'talk.dart';
import 'today.dart';
import 'world.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Store.instance.load();
    Reminders.instance.askPermission();
    Reminders.openTab.addListener(_fromNotification);
    _fromNotification();
  }

  void _fromNotification() {
    final t = Reminders.openTab.value;
    if (t == null) return;
    Reminders.openTab.value = null;
    if (mounted) setState(() => _tab = t);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Reminders.openTab.removeListener(_fromNotification);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back to the app refreshes the list and the next 14 days of reminders.
    if (state == AppLifecycleState.resumed) Store.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['', 'Today', 'Talk', 'People', 'Insights'];
    return Scaffold(
      appBar: AppBar(
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(titles[_tab], style: const TextStyle(fontWeight: FontWeight.w600)),
          if (Store.instance.demo) ...[
            const SizedBox(width: 10),
            const Pill('Demo'),
          ],
        ]),
        actions: [
          if (_tab == 2 || _tab == 3)
            IconButton(
              tooltip: 'Go through your contacts',
              icon: const Icon(Icons.contacts_outlined, color: Glow.haze),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactDeckScreen())),
            ),
          if (_tab == 3)
            IconButton(
              tooltip: 'Family tree',
              icon: const Icon(Icons.account_tree_outlined, color: Glow.haze),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilyTreeScreen())),
            ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.tune_rounded, color: Glow.haze),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          const WorldScreen(),
          TodayScreen(onTalk: () => setState(() => _tab = 2)),
          const TalkScreen(),
          const PeopleScreen(),
          const InsightsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.public_rounded), label: 'World'),
          NavigationDestination(icon: Icon(Icons.wb_twilight_rounded), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.mic_none_rounded), selectedIcon: Icon(Icons.mic_rounded), label: 'Talk'),
          NavigationDestination(icon: Icon(Icons.people_outline_rounded), selectedIcon: Icon(Icons.people_rounded), label: 'People'),
          NavigationDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights_rounded), label: 'Insights'),
        ],
      ),
    );
  }
}
