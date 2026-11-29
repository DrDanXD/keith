import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';

/// Email code sign in. No passwords. Supabase emails a code, you type it.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _sent = false;
  bool _busy = false;
  String? _msg;

  GoTrueClient get _auth => Supabase.instance.client.auth;

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _msg = 'Type a real email.');
      return;
    }
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      await _auth.signInWithOtp(email: email, shouldCreateUser: true);
      setState(() => _sent = true);
    } on AuthException catch (e) {
      setState(() => _msg = e.message);
    } catch (e) {
      setState(() => _msg = e.toString());
    }
    setState(() => _busy = false);
  }

  Future<void> _verify() async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      await _auth.verifyOTP(type: OtpType.email, token: _code.text.trim(), email: _email.text.trim());
    } on AuthException catch (e) {
      setState(() => _msg = e.message);
    } catch (e) {
      setState(() => _msg = e.toString());
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Label('Butterflies', color: Glow.gold),
                const SizedBox(height: 12),
                Text(
                  'The people who\nchanged your path.',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w600, height: 1.15),
                ),
                const SizedBox(height: 10),
                const Text('Talk. Claude remembers them. You never lose touch.', style: TextStyle(color: Glow.mist)),
                const SizedBox(height: 32),
                TextField(
                  controller: _email,
                  enabled: !_sent,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                if (_sent) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    decoration: const InputDecoration(labelText: 'Code from your email'),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy ? null : (_sent ? _verify : _send),
                    child: Text(_busy ? 'One sec' : (_sent ? 'Sign in' : 'Email me a code')),
                  ),
                ),
                if (_sent)
                  TextButton(
                    onPressed: _busy ? null : () => setState(() => _sent = false),
                    child: const Text('Use a different email', style: TextStyle(color: Glow.mist)),
                  ),
                if (_msg != null) ...[
                  const SizedBox(height: 12),
                  Text(_msg!, style: const TextStyle(color: Glow.danger)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
