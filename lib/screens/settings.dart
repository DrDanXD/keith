import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/repo.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import '../theme.dart';
import '../widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _r = Reminders.instance;
  bool _busy = false;

  String _fmt(int h, int m) => TimeOfDay(hour: h, minute: m).format(context);

  Future<void> _pick(bool morning) async {
    final t = await showTimePicker(
      context: context,
      initialTime: morning
          ? TimeOfDay(hour: _r.morningH, minute: _r.morningM)
          : TimeOfDay(hour: _r.eveningH, minute: _r.eveningM),
    );
    if (t == null) return;
    if (morning) {
      await _r.saveTimes(mh: t.hour, mm: t.minute);
    } else {
      await _r.saveTimes(eh: t.hour, em: t.minute);
    }
    await _r.reschedule(Store.instance.people);
    setState(() {});
  }

  Future<void> _import() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['json']);
    if (file == null) return;
    setState(() => _busy = true);
    try {
      final raw = utf8.decode(await file.readAsBytes());
      final n = await Repo.importJson(raw);
      await Store.instance.load();
      if (mounted) toast(context, 'Imported $n people. Placing them on the Earth.');
      await Store.instance.locate();
    } catch (e) {
      if (mounted) toast(context, 'Import failed: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<String?> _ask(String title, String hint, String initial) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: Glow.bg2,
        title: Text(title),
        content: TextField(controller: c, autofocus: true, minLines: 1, maxLines: 5, decoration: InputDecoration(hintText: hint)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
  }

  Future<void> _setHome() async {
    final prefs = await SharedPreferences.getInstance();
    final city = await _ask('Home city', 'e.g. Baltimore', prefs.getString('home_city') ?? '');
    if (city == null || city.isEmpty) return;
    setState(() => _busy = true);
    try {
      final at = await Repo.locateCity(city);
      if (at == null) {
        if (mounted) toast(context, 'Claude could not find that place.');
      } else {
        await prefs.setString('home_city', city);
        await prefs.setDouble('home_lat', at.$1);
        await prefs.setDouble('home_lng', at.$2);
        if (mounted) toast(context, 'Home set. Reopen the app to redraw the lines.');
      }
    } catch (e) {
      if (mounted) toast(context, 'Could not set home: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _deleteAccount() async {
    final ok = await confirm(
      context,
      'Delete your account?',
      'This deletes your account and every person you saved. You cannot undo it.',
      yes: 'Delete everything',
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await Repo.deleteAccount();
      Store.instance.clear();
      if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
    } catch (e) {
      if (mounted) {
        toast(context, 'Could not delete: $e');
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 40),
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 4), child: Label('Reminders')),
            SwitchListTile(
              activeThumbColor: Glow.gold,
              title: const Text('Reminders'),
              value: _r.on,
              onChanged: (v) async {
                await _r.saveTimes(enabled: v);
                await _r.reschedule(Store.instance.people);
                setState(() {});
              },
            ),
            ListTile(
              title: const Text('Morning: who to ping'),
              trailing: Text(_fmt(_r.morningH, _r.morningM), style: const TextStyle(color: Glow.gold)),
              onTap: () => _pick(true),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(children: [
                const Expanded(child: Text('Ask me about good souls I met')),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Daily')),
                    ButtonSegment(value: true, label: Text('Weekly')),
                  ],
                  selected: {_r.weekly},
                  onSelectionChanged: (s) async {
                    await _r.saveTimes(weeklyLog: s.first);
                    await _r.reschedule(Store.instance.people);
                    setState(() {});
                  },
                ),
              ]),
            ),
            ListTile(
              title: Text(_r.weekly ? 'Sunday evening: who did you meet this week?' : 'Evening: who did you meet today?'),
              trailing: Text(_fmt(_r.eveningH, _r.eveningM), style: const TextStyle(color: Glow.gold)),
              onTap: () => _pick(false),
            ),
            ListTile(
              title: const Text('Send a test notification'),
              onTap: () async {
                await _r.askPermission();
                await _r.testNow();
              },
            ),
            const Padding(padding: EdgeInsets.fromLTRB(16, 20, 16, 4), child: Label('About you')),
            ListTile(
              title: const Text('What I am up to right now'),
              subtitle: Text(
                Store.instance.aboutMe.isEmpty ? 'Used in life updates to mentors' : Store.instance.aboutMe,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Glow.mist),
              ),
              onTap: () async {
                final v = await _ask('What are you up to?', 'e.g. MiM at Johns Hopkins, building Butterflies, aiming for healthcare strategy in Boston', Store.instance.aboutMe);
                if (v != null) {
                  await Store.instance.setAboutMe(v);
                  setState(() {});
                }
              },
            ),
            ListTile(
              title: const Text('Home city'),
              subtitle: const Text('Where your lines start on the Earth', style: TextStyle(color: Glow.mist)),
              onTap: _setHome,
            ),
            const Padding(padding: EdgeInsets.fromLTRB(16, 20, 16, 4), child: Label('Your people')),
            ListTile(
              title: const Text('Place everyone on the Earth'),
              subtitle: const Text('Claude finds each city', style: TextStyle(color: Glow.mist)),
              onTap: () async {
                setState(() => _busy = true);
                try {
                  final n = await Store.instance.locate();
                  if (mounted) toast(context, 'Placed $n people.');
                } catch (e) {
                  if (mounted) toast(context, 'Could not place them: $e');
                }
                if (mounted) setState(() => _busy = false);
              },
            ),
            ListTile(
              title: const Text('Import from file'),
              subtitle: const Text('butterflies-people.json', style: TextStyle(color: Glow.mist)),
              trailing: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : null,
              onTap: _import,
            ),
            const Padding(padding: EdgeInsets.fromLTRB(16, 20, 16, 4), child: Label('Demo mode')),
            SwitchListTile(
              activeThumbColor: Glow.gold,
              title: const Text('Show made-up people'),
              subtitle: const Text('For screen recordings. Your real people stay hidden and untouched. Nothing is saved.',
                  style: TextStyle(color: Glow.mist)),
              value: Store.instance.demo,
              onChanged: (v) async {
                await Store.instance.setDemo(v);
                setState(() {});
              },
            ),
            const Padding(padding: EdgeInsets.fromLTRB(16, 20, 16, 4), child: Label('Account')),
            ListTile(title: const Text('Signed in as'), subtitle: Text(email, style: const TextStyle(color: Glow.mist))),
            ListTile(
              title: const Text('Sign out'),
              onTap: () async {
                await Supabase.instance.client.auth.signOut();
                Store.instance.clear();
                if (context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
              },
            ),
            ListTile(
              title: const Text('Delete account', style: TextStyle(color: Glow.danger)),
              onTap: _deleteAccount,
            ),
          ],
        ),
      ),
    );
  }
}
