import 'package:flutter/material.dart';

import '../data/repo.dart';
import '../services/ear.dart';
import '../theme.dart';
import '../widgets.dart';
import 'contact_deck.dart';
import 'review.dart';

/// Hold nothing. Tap once, talk as long as you want, tap again.
/// Butterflies only listens and writes. It never talks back.
class TalkScreen extends StatefulWidget {
  const TalkScreen({super.key});
  @override
  State<TalkScreen> createState() => _TalkScreenState();
}

class _TalkScreenState extends State<TalkScreen> {
  final _ear = Ear();
  final _box = TextEditingController();
  bool _sorting = false;

  @override
  void initState() {
    super.initState();
    _ear.addListener(_sync);
  }

  void _sync() {
    if (_ear.isListening) {
      final t = _ear.text;
      _box.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ear.removeListener(_sync);
    _ear.dispose();
    _box.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_ear.isListening) {
      await _ear.stop();
    } else {
      _ear.setText(_box.text);
      await _ear.start();
    }
  }

  Future<void> _sort() async {
    if (_ear.isListening) await _ear.stop();
    final text = _box.text.trim();
    if (text.isEmpty) {
      toast(context, 'Say or type something first.');
      return;
    }
    setState(() => _sorting = true);
    try {
      final proposals = await Repo.extract(text);
      if (!mounted) return;
      if (proposals.isEmpty) {
        toast(context, 'Claude found no people in that.');
      } else {
        final saved = await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => ReviewScreen(dump: text, proposals: proposals)),
        );
        if (saved == true) {
          _box.clear();
          _ear.clear();
        }
      }
    } catch (e) {
      if (mounted) toast(context, 'Claude could not sort it: $e');
    }
    if (mounted) setState(() => _sorting = false);
  }

  @override
  Widget build(BuildContext context) {
    final on = _ear.isListening;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Who did you meet? Who shaped you? Talk as long as you like.',
            style: TextStyle(color: Glow.mist),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactDeckScreen())),
            icon: const Icon(Icons.contacts_outlined, size: 18),
            label: const Text('Go through your phone contacts'),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: TextField(
              controller: _box,
              readOnly: on,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: const TextStyle(fontSize: 17, height: 1.45),
              decoration: InputDecoration(
                hintText: on ? 'Listening…' : 'Tap the mic and talk, or type here.',
              ),
            ),
          ),
          if (_ear.error != null) ...[
            const SizedBox(height: 8),
            Text(_ear.error!, style: const TextStyle(color: Glow.danger)),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              GestureDetector(
                onTap: _sorting ? null : _toggle,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on ? Glow.gold : Glow.glass,
                    border: Border.all(color: on ? Glow.gold : Glow.line, width: 1.5),
                    boxShadow: on ? [BoxShadow(color: Glow.gold.withValues(alpha: 0.35), blurRadius: 28)] : null,
                  ),
                  child: Icon(on ? Icons.stop_rounded : Icons.mic_rounded, size: 32, color: on ? Glow.goldInk : Glow.ink),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _sorting ? null : _sort,
                  icon: _sorting
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: Text(_sorting ? 'Claude is sorting' : 'Sort with Claude'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
