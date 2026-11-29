import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/repo.dart';
import '../data/store.dart';
import '../models/person.dart';
import '../services/ear.dart';
import '../theme.dart';
import '../widgets.dart';

/// Contact deck: iOS asks "Allow access to your contacts", then you go
/// through your phone one person at a time. Swipe left to skip. Swipe
/// right and say how you know them. Only the people you keep are saved.
///
/// Motion follows interface-craft: 1:1 tracking while the finger is down,
/// a velocity-seeded spring or fling when it lifts, linked values for the
/// stamps and the card underneath, no animation on the keyboard path.
class ContactDeckScreen extends StatefulWidget {
  const ContactDeckScreen({super.key});
  @override
  State<ContactDeckScreen> createState() => _ContactDeckScreenState();
}

class _C {
  _C(this.name, this.phones, this.org, this.title, this.photo);
  final String name;
  final List<String> phones;
  final String org;
  final String title;
  final Uint8List? photo;
}

enum _Phase { intro, asking, denied, loading, deck, done }

// Strong ease-out and Apple's default spring (response 0.4, damping ratio 1.0).
const _easeOut = Cubic(0.23, 1, 0.32, 1);
const _spring = SpringDescription(mass: 1, stiffness: 247, damping: 31.4);

final _biz = RegExp(
  r'\b(uber|lyft|ola|swiggy|zomato|amazon|bank|care|support|service|services|pharmacy|clinic|hospital|hotel|taxi|cab|delivery|pizza|restaurant|store|mart|shop|airtel|jio|vodafone|insurance|ltd|llc|inc|helpline|customer|courier|salon|gym)\b',
  caseSensitive: false,
);

class _ContactDeckScreenState extends State<ContactDeckScreen> with TickerProviderStateMixin {
  _Phase _phase = _Phase.intro;
  List<_C> _deck = [];
  int _i = 0;
  int _kept = 0;
  final List<(int, bool)> _past = []; // (index, was kept)
  final List<String> _keptIds = [];

  Offset _drag = Offset.zero;
  late final AnimationController _ctl = AnimationController.unbounded(vsync: this)..addListener(_tick);
  Offset _from = Offset.zero, _to = Offset.zero;
  bool _springing = false;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _tick() {
    setState(() {
      if (_springing) {
        _drag = _from * _ctl.value; // spring runs 1 -> 0
      } else {
        _drag = Offset.lerp(_from, _to, _easeOut.transform(_ctl.value.clamp(0.0, 1.0)))!;
      }
    });
  }

  // ---------------- permission + loading ----------------

  Future<void> _ask() async {
    setState(() => _phase = _Phase.asking);
    final ok = await FlutterContacts.requestPermission(readonly: true);
    if (!mounted) return;
    if (!ok) {
      setState(() => _phase = _Phase.denied);
      return;
    }
    setState(() => _phase = _Phase.loading);
    final raw = await FlutterContacts.getContacts(withProperties: true, withThumbnail: true);
    final known = <String>{};
    for (final p in Store.instance.people) {
      known.add(p.name.trim().toLowerCase());
      final d = p.contact.replaceAll(RegExp(r'\D'), '');
      if (d.length >= 7) known.add(d.substring(math.max(0, d.length - 10)));
    }
    final seen = <String>{};
    final out = <_C>[];
    for (final c in raw) {
      final name = c.displayName.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (name.isEmpty) continue;
      final phones = c.phones.map((p) => p.number.trim()).where((s) => s.isNotEmpty).toList();
      final org = c.organizations.isNotEmpty ? c.organizations.first.company.trim() : '';
      final title = c.organizations.isNotEmpty ? c.organizations.first.title.trim() : '';
      if (_biz.hasMatch('$name $org')) continue;
      final digits = phones.isEmpty ? '' : phones.first.replaceAll(RegExp(r'\D'), '');
      final key = digits.length >= 7 ? digits.substring(math.max(0, digits.length - 10)) : name.toLowerCase();
      if (!seen.add(key)) continue;
      if (known.contains(key) || known.contains(name.toLowerCase())) continue; // already in Butterflies
      out.add(_C(name, phones, org, title, c.thumbnail));
    }
    // People with a job, a company or a photo first: they are more often the ones that matter.
    out.sort((a, b) {
      int score(_C c) => (c.org.isNotEmpty || c.title.isNotEmpty ? 2 : 0) + (c.photo != null ? 1 : 0);
      final s = score(b).compareTo(score(a));
      return s != 0 ? s : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    if (!mounted) return;
    setState(() {
      _deck = out;
      _i = 0;
      _phase = out.isEmpty ? _Phase.done : _Phase.deck;
    });
  }

  // ---------------- gestures ----------------

  void _onStart(DragStartDetails _) {
    _ctl.stop();
    _springing = false;
  }

  void _onUpdate(DragUpdateDetails d) => setState(() => _drag += d.delta); // 1:1, no spring while tracking

  void _onEnd(DragEndDetails d, double width) {
    final vx = d.velocity.pixelsPerSecond.dx;
    if (_drag.dx > width * 0.4 || vx > 700) {
      _fling(1, vx);
    } else if (_drag.dx < -width * 0.4 || vx < -700) {
      _fling(-1, vx);
    } else {
      // Snap back with a spring seeded by the release velocity, so there is no seam.
      _from = _drag;
      _springing = true;
      final rel = _drag.dx.abs() < 1 ? 0.0 : -vx / _drag.dx;
      _ctl.value = 1;
      _ctl.animateWith(SpringSimulation(_spring, 1, 0, rel));
    }
  }

  Future<void> _fling(int dir, [double vx = 0]) async {
    if (_i >= _deck.length || (_ctl.isAnimating && !_springing)) return;
    final w = MediaQuery.sizeOf(context).width;
    _springing = false;
    _from = _drag;
    _to = Offset(dir * w * 1.3, _drag.dy + 40);
    final speed = math.max(vx.abs(), 1600.0); // leave at least as fast as a flick
    final ms = ((_to.dx - _from.dx).abs() / speed * 1000).clamp(180, 320).round();
    final reduce = MediaQuery.disableAnimationsOf(context);
    _ctl.value = 0;
    await _ctl.animateTo(1, duration: Duration(milliseconds: reduce ? 1 : ms), curve: Curves.linear);
    if (!mounted) return;
    HapticFeedback.selectionClick();
    final c = _deck[_i];
    setState(() {
      _past.add((_i, dir > 0));
      _i++;
      _drag = Offset.zero;
      if (_i >= _deck.length) _phase = _Phase.done;
    });
    if (dir > 0) _keep(c);
  }

  void _undo() {
    if (_past.isEmpty || _ctl.isAnimating) return;
    final (idx, wasKept) = _past.removeLast();
    setState(() {
      _i = idx;
      _drag = Offset.zero;
      _phase = _Phase.deck;
      if (wasKept && _kept > 0) _kept--;
    });
    if (wasKept && _keptIds.isNotEmpty) {
      final id = _keptIds.removeLast();
      Repo.delete(id).then((_) => Store.instance.load());
    }
  }

  // ---------------- keeping someone ----------------

  Future<void> _keep(_C c) async {
    final story = await showModalBottomSheet<_Story>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x73020408),
      builder: (_) => _StorySheet(name: c.name),
    );
    if (!mounted) return;
    final s = story ?? const _Story([], '');
    // Save straight away so nobody is lost, then let Claude write the card in the background.
    final p = Person(
      name: c.name,
      contact: c.phones.isEmpty ? '' : c.phones.first,
      relation: [c.title, c.org].where((x) => x.isNotEmpty).join(', '),
      story: s.text,
      ring: 2,
      createdAt: DateTime.now(),
    );
    try {
      final saved = await Repo.save(p);
      if (saved.id != null) _keptIds.add(saved.id!);
      if (!mounted) return;
      setState(() => _kept++);
      if (mounted) toast(context, s.isEmpty ? 'Kept ${p.firstName}. Add the story later.' : 'Kept ${p.firstName}. Claude is writing the card.');
      if (!s.isEmpty) unawaited(_clean(saved, c, s));
      await Store.instance.load();
    } catch (e) {
      if (mounted) toast(context, 'Could not save ${p.firstName}: $e');
    }
  }

  Future<void> _clean(Person p, _C c, _Story s) async {
    try {
      final said = [
        'I just went through my phone contacts and kept ${c.name}${c.org.isNotEmpty ? ' (${c.org})' : ''}.',
        if (s.chips.isNotEmpty) 'How I know them: ${s.chips.join(', ')}.',
        if (s.text.isNotEmpty) s.text,
      ].join(' ');
      final found = await Repo.extract(said);
      if (found.isEmpty) return;
      final m = found.firstWhere(
        (x) => (x['name'] ?? '').toString().toLowerCase().contains(p.firstName.toLowerCase()),
        orElse: () => found.first,
      );
      String str(String k) => (m[k] ?? '').toString().trim();
      p
        ..relation = str('relation').isNotEmpty ? str('relation') : p.relation
        ..slice = str('slice').isNotEmpty ? str('slice') : p.slice
        ..ring = (m['ring'] as num?)?.toInt() ?? p.ring
        ..story = str('story').isNotEmpty ? str('story') : p.story
        ..toTell = str('to_tell')
        ..give = str('give')
        ..needs = str('needs')
        ..city = str('city').isNotEmpty ? str('city') : p.city
        ..lat = (m['lat'] as num?)?.toDouble() ?? p.lat
        ..lng = (m['lng'] as num?)?.toDouble() ?? p.lng
        ..roles = ((m['roles'] as List?) ?? const []).map((e) => '$e').toList();
      await Repo.save(p);
      await Store.instance.load();
    } catch (_) {
      // The person is already saved with your own words. Claude's card is a bonus.
    }
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Glow.bg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Your contacts', style: TextStyle(fontWeight: FontWeight.w600)),
        actions: [
          if (_phase == _Phase.deck || _phase == _Phase.done)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: Pill('Kept $_kept', gold: true)),
            ),
        ],
      ),
      body: Stack(children: [
        const Positioned.fill(child: _Glow()),
        SafeArea(child: _body()),
      ]),
    );
  }

  Widget _body() {
    switch (_phase) {
      case _Phase.intro:
      case _Phase.asking:
        return _Intro(busy: _phase == _Phase.asking, onAllow: _ask);
      case _Phase.denied:
        return _Denied(onRetry: _ask);
      case _Phase.loading:
        return const Center(child: Text('Reading your contacts…', style: TextStyle(color: Glow.mist)));
      case _Phase.done:
        return _Done(total: _deck.length, kept: _kept, onUndo: _past.isEmpty ? null : _undo);
      case _Phase.deck:
        return _deckView();
    }
  }

  Widget _deckView() {
    final c = _deck[_i];
    final next = _i + 1 < _deck.length ? _deck[_i + 1] : null;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth - 32;
      final p = (_drag.dx.abs() / (w * 0.35)).clamp(0.0, 1.0);
      return Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Column(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(value: _i / _deck.length, minHeight: 3, color: Glow.gold, backgroundColor: Glow.line),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Text('${_i + 1} of ${_deck.length}',
                  style: const TextStyle(color: Glow.mist, fontSize: 12.5, fontFeatures: [FontFeature.tabularFigures()])),
            ),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Stack(children: [
              if (next != null)
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.6 + 0.4 * p,
                    child: Transform.translate(
                      offset: Offset(0, 10 - 10 * p),
                      child: Transform.scale(scale: 0.95 + 0.05 * p, child: _Card(c: next, prompt: _prompt(_i + 1, next))),
                    ),
                  ),
                ),
              Positioned.fill(
                child: GestureDetector(
                  onPanStart: _onStart,
                  onPanUpdate: _onUpdate,
                  onPanEnd: (d) => _onEnd(d, w),
                  child: Transform.translate(
                    offset: Offset(_drag.dx, _drag.dy * 0.25),
                    child: Transform.rotate(
                      angle: _drag.dx * 0.0007,
                      alignment: const Alignment(0, 0.8),
                      child: _Card(
                        c: c,
                        prompt: _prompt(_i, c),
                        keep: _drag.dx > 0 ? p : 0,
                        skip: _drag.dx < 0 ? p : 0,
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _Round(size: 46, onTap: _past.isEmpty ? null : _undo, tooltip: 'Undo', child: const Icon(Icons.undo_rounded, size: 20, color: Glow.mist)),
            const SizedBox(width: 20),
            _Round(size: 64, onTap: () => _fling(-1), tooltip: 'Skip', child: const Icon(Icons.close_rounded, size: 28, color: Color(0xFFFF9B85))),
            const SizedBox(width: 20),
            _Round(size: 72, primary: true, onTap: () => _fling(1), tooltip: 'Keep', child: const Icon(Icons.favorite_rounded, size: 28, color: Glow.goldInk)),
            const SizedBox(width: 20),
            const SizedBox(width: 46),
          ]),
        ),
        const Text('Swipe right to keep, left to skip', style: TextStyle(color: Glow.dim, fontSize: 12)),
        const SizedBox(height: 8),
      ]);
    });
  }

  static const _prompts = ['How do you know {n}?', 'Who is {n} to you?', 'What did {n} change for you?', 'When did you last talk to {n}?'];
  String _prompt(int i, _C c) => _prompts[i % _prompts.length].replaceAll('{n}', c.name.split(' ').first);
}

// ---------------- pieces ----------------

class _Glow extends StatelessWidget {
  const _Glow();
  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.9, -1.1),
            radius: 1.3,
            colors: [Color(0x38408CDC), Color(0x0005070C)],
          ),
        ),
      );
}

class _Glass extends StatelessWidget {
  const _Glass({required this.child, this.radius = 20, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final double radius;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x14FFFFFF), Color(0x0BFFFFFF)],
              ),
              borderRadius: BorderRadius.circular(radius),
              border: const Border(
                top: BorderSide(color: Color(0x2EFFFFFF)),
                left: BorderSide(color: Color(0x16FFFFFF)),
                right: BorderSide(color: Color(0x16FFFFFF)),
                bottom: BorderSide(color: Color(0x16FFFFFF)),
              ),
            ),
            child: child,
          ),
        ),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.c, required this.prompt, this.keep = 0, this.skip = 0});
  final _C c;
  final String prompt;
  final double keep;
  final double skip;

  String get _initials {
    final w = c.name.split(RegExp(r'\s+')).where((x) => x.isNotEmpty && !RegExp(r'^(jr|sr|ii|iii|iv)\.?$', caseSensitive: false).hasMatch(x)).toList();
    if (w.isEmpty) return '?';
    final a = w.first.characters.first;
    final b = w.length > 1 ? w.last.characters.first : '';
    return (a + b).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final sub = [c.title, c.org].where((x) => x.isNotEmpty).join(' · ');
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment(-0.3, -1),
          end: Alignment(0.3, 1),
          colors: [Color(0xFF12233A), Color(0xFF0A1220), Color(0xFF070B12)],
          stops: [0, 0.55, 1],
        ),
        border: Border.all(color: const Color(0x26FFFFFF)),
        boxShadow: const [BoxShadow(color: Color(0xCC000000), blurRadius: 40, offset: Offset(0, 24), spreadRadius: -24)],
      ),
      child: Stack(children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Center(
              child: Container(
                width: 132,
                height: 132,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(center: Alignment(-0.4, -0.5), colors: [Color(0x47A8D8FF), Color(0x0FA8D8FF)]),
                  border: Border.all(color: const Color(0x59A8D8FF), width: 1.5),
                ),
                alignment: Alignment.center,
                child: c.photo != null
                    ? Image.memory(c.photo!, fit: BoxFit.cover, width: 132, height: 132, gaplessPlayback: true)
                    : Text(_initials, style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w600, letterSpacing: -1)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: const TextStyle(fontSize: 28, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: -0.8)),
              if (sub.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(sub, style: const TextStyle(color: Glow.haze, fontSize: 14)),
              ],
              if (c.phones.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(c.phones.first, style: const TextStyle(color: Glow.mist, fontSize: 13.5, fontFeatures: [FontFeature.tabularFigures()])),
              ],
              const SizedBox(height: 16),
              _Glass(
                radius: 16,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Prompt', style: TextStyle(color: Glow.mist, fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(prompt, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -0.4)),
                  ]),
                ),
              ),
            ]),
          ),
        ]),
        Positioned(top: 22, left: 20, child: _Stamp('KEEP', const Color(0xFF9FE3C4), -0.14, keep)),
        Positioned(top: 22, right: 20, child: _Stamp('SKIP', const Color(0xFFFF9B85), 0.14, skip)),
      ]),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp(this.text, this.color, this.angle, this.opacity);
  final String text;
  final Color color;
  final double angle;
  final double opacity;
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: angle,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(border: Border.all(color: color, width: 2), borderRadius: BorderRadius.circular(10)),
            child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 15, letterSpacing: 0.5)),
          ),
        ),
      );
}

/// Round action button with press feedback (scale 0.95 on press, 140ms ease-out).
class _Round extends StatefulWidget {
  const _Round({required this.size, required this.child, required this.tooltip, this.onTap, this.primary = false});
  final double size;
  final Widget child;
  final String tooltip;
  final VoidCallback? onTap;
  final bool primary;
  @override
  State<_Round> createState() => _RoundState();
}

class _RoundState extends State<_Round> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      label: widget.tooltip,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.95 : 1,
          duration: const Duration(milliseconds: 140),
          curve: _easeOut,
          child: Opacity(
            opacity: enabled ? 1 : 0.35,
            child: Container(
              width: widget.size,
              height: widget.size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: widget.primary
                    ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFC4E5FF), Color(0xFF93CCFB)])
                    : null,
                color: widget.primary ? null : const Color(0x14FFFFFF),
                border: widget.primary ? null : Border.all(color: const Color(0x26FFFFFF)),
                boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -12)],
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Apple's rule: explain why before the system asks. The system alert itself
/// cannot be styled, so this screen does the explaining.
class _Intro extends StatelessWidget {
  const _Intro({required this.busy, required this.onAllow});
  final bool busy;
  final VoidCallback onAllow;
  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: [
          const Text('Who in your phone actually shaped you?',
              style: TextStyle(fontSize: 30, height: 1.08, fontWeight: FontWeight.w700, letterSpacing: -1)),
          const SizedBox(height: 12),
          const Text(
            'One contact at a time. Swipe left if they don\'t matter. Swipe right and say how you know them. Butterflies only keeps the people you keep.',
            style: TextStyle(color: Glow.haze, fontSize: 15.5, height: 1.45),
          ),
          const SizedBox(height: 24),
          const _Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Point(Icons.lock_outline_rounded, 'Your contacts stay on your phone', 'Butterflies reads them here to show the cards. Nothing is uploaded unless you keep someone.'),
              SizedBox(height: 14),
              _Point(Icons.favorite_border_rounded, 'Only the people you keep are saved', 'Their name and number, plus what you say about them.'),
              SizedBox(height: 14),
              _Point(Icons.auto_awesome_outlined, 'Claude only sees your story', 'It turns what you say into a clean card. It never sees the people you skip.'),
            ]),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: busy ? null : onAllow,
              child: Text(busy ? 'Waiting for iOS…' : 'Allow access to contacts', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 10),
          const Text('iOS will ask you next. You can choose all contacts or only some.',
              textAlign: TextAlign.center, style: TextStyle(color: Glow.dim, fontSize: 12.5)),
        ],
      );
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.title, this.text);
  final IconData icon;
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: Glow.gold, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
            const SizedBox(height: 2),
            Text(text, style: const TextStyle(color: Glow.mist, fontSize: 13, height: 1.4)),
          ]),
        ),
      ]);
}

class _Denied extends StatelessWidget {
  const _Denied({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.contacts_outlined, size: 40, color: Glow.mist),
          const SizedBox(height: 14),
          const Text('Contacts are off for Butterflies', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Text('Turn them on in Settings, then come back. You can still add people by talking.',
              textAlign: TextAlign.center, style: TextStyle(color: Glow.mist, height: 1.45)),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => launchUrl(Uri.parse('app-settings:')),
            child: const Text('Open Settings'),
          ),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ]),
      );
}

class _Done extends StatelessWidget {
  const _Done({required this.total, required this.kept, this.onUndo});
  final int total;
  final int kept;
  final VoidCallback? onUndo;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(total == 0 ? 'Everyone is already here' : 'That\'s everyone',
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.8)),
          const SizedBox(height: 8),
          Text(
            total == 0
                ? 'Every contact on your phone is already in Butterflies, or looks like a business.'
                : 'You kept $kept of $total. They are on your map now, and Claude is finishing their cards.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Glow.haze, height: 1.45),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
          if (onUndo != null) TextButton(onPressed: onUndo, child: const Text('Undo last')),
        ]),
      );
}

// ---------------- the story sheet ----------------

class _Story {
  const _Story(this.chips, this.text);
  final List<String> chips;
  final String text;
  bool get isEmpty => chips.isEmpty && text.trim().isEmpty;
}

class _StorySheet extends StatefulWidget {
  const _StorySheet({required this.name});
  final String name;
  @override
  State<_StorySheet> createState() => _StorySheetState();
}

class _StorySheetState extends State<_StorySheet> {
  static const _chipList = ['Family', 'Childhood', 'School', 'College', 'Friend', 'Work', 'Mentor', 'Founder', 'Met once', 'Neighbour'];
  final _sel = <String>{};
  final _text = TextEditingController();
  final _ear = Ear();

  @override
  void initState() {
    super.initState();
    _ear.addListener(() {
      if (_ear.isListening) _text.text = _ear.text;
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ear.dispose(); // cancels listening
    _text.dispose();
    super.dispose();
  }

  Future<void> _mic() async {
    if (_ear.isListening) {
      await _ear.stop();
      _text.text = _ear.text;
    } else {
      _ear.setText(_text.text);
      await _ear.start();
    }
  }

  void _close(bool later) async {
    if (_ear.isListening) await _ear.stop();
    if (!mounted) return;
    Navigator.pop(context, later ? const _Story([], '') : _Story(_sel.toList(), _text.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final first = widget.name.split(' ').first;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
          child: Container(
            decoration: const BoxDecoration(
              color: Color(0xE60E141E),
              border: Border(top: BorderSide(color: Color(0x26FFFFFF))),
            ),
            padding: EdgeInsets.fromLTRB(18, 10, 18, 18 + MediaQuery.paddingOf(context).bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(
                child: Container(width: 38, height: 5, decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(3))),
              ),
              const SizedBox(height: 14),
              Text('How do you know $first?', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
              const SizedBox(height: 4),
              const Text('Tap what fits, then say the story. Where you met, what they did for you, what they do now.',
                  style: TextStyle(color: Glow.mist, fontSize: 13.5, height: 1.4)),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in _chipList)
                  FilterChip(
                    label: Text(c),
                    selected: _sel.contains(c),
                    showCheckmark: false,
                    selectedColor: Glow.gold,
                    labelStyle: TextStyle(color: _sel.contains(c) ? Glow.goldInk : Glow.ink),
                    onSelected: (on) => setState(() => on ? _sel.add(c) : _sel.remove(c)),
                  ),
              ]),
              const SizedBox(height: 14),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: TextField(
                    controller: _text,
                    minLines: 3,
                    maxLines: 6,
                    style: const TextStyle(fontSize: 16, height: 1.45),
                    decoration: InputDecoration(hintText: '$first was my roommate at VIT. He got me my first internship…'),
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: _mic,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: _easeOut,
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _ear.isListening ? Glow.gold : const Color(0x14FFFFFF),
                      border: Border.all(color: const Color(0x26FFFFFF)),
                      boxShadow: _ear.isListening ? const [BoxShadow(color: Color(0x24A8D8FF), spreadRadius: 7)] : null,
                    ),
                    child: Icon(Icons.mic_rounded, color: _ear.isListening ? Glow.goldInk : Glow.ink),
                  ),
                ),
              ]),
              if (_ear.error != null) ...[
                const SizedBox(height: 6),
                Text(_ear.error!, style: const TextStyle(color: Glow.danger, fontSize: 12.5)),
              ],
              const SizedBox(height: 8),
              const Text('Ideas: the first time you met · what you owe them · what they need right now',
                  style: TextStyle(color: Glow.dim, fontSize: 12.5)),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => _close(true), child: const Text('Just keep, tell later'))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton(onPressed: () => _close(false), child: const Text('Save and next'))),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
