import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'data/store.dart';
import 'screens/home.dart';
import 'screens/sign_in.dart';
import 'services/reminders.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (isConfigured) {
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
  }
  await Reminders.instance.init();
  // Without a Supabase project the app can still run in demo mode with made-up people.
  var demoOnly = false;
  if (!isConfigured) {
    final prefs = await SharedPreferences.getInstance();
    demoOnly = prefs.getBool('demo') ?? false;
  }
  runApp(ButterfliesApp(demoOnly: demoOnly));
}

class ButterfliesApp extends StatelessWidget {
  const ButterfliesApp({super.key, this.demoOnly = false});
  final bool demoOnly;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Butterflies',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: isConfigured ? const AuthGate() : (demoOnly ? const HomeScreen() : const _NotConfigured()),
    );
  }
}

/// Shows sign in when signed out, the app when signed in.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) => auth.currentSession == null ? const SignInScreen() : const HomeScreen(),
    );
  }
}

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();

  Future<void> _demo(BuildContext context) async {
    await Store.instance.setDemo(true);
    if (context.mounted) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Butterflies', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -1)),
              const SizedBox(height: 10),
              const Text(
                'Not connected to your account yet. Try the demo with made-up people, or connect it with env.json (README step 4).',
                textAlign: TextAlign.center,
                style: TextStyle(color: Glow.haze, height: 1.45),
              ),
              const SizedBox(height: 22),
              FilledButton(onPressed: () => _demo(context), child: const Text('Try the demo')),
            ]),
          ),
        ),
      );
}
