import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/repo.dart';
import '../data/roles.dart';
import '../data/store.dart';
import '../models/person.dart';
import '../theme.dart';
import '../widgets.dart';
import 'mission.dart';
import 'person_sheet.dart';

/// Insights: who you have, who your goals need, and who to reach next.
/// Power map from Never Eat Alone's chapter on connectors, a chat with Claude
/// about your own people, and the Relationship Action Plan one tap away.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});
  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _Msg {
  _Msg(this.role, this.text, [this.people = const []]);
  final String role; // 'user' or 'assistant'
  String text;
  List<Person> people;
}

class _InsightsScreenState extends State<InsightsScreen> {
  final _store = Store.instance;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _chat = [];
  bool _asking = false;
  bool _tagging = false;
  bool _power = true;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<Person> get _active => _store.people.where((p) => !p.lost).toList();

  List<Person> _mentioned(String text) {
    final t = ' ${text.toLowerCase()} ';
    final out = <Person>[];
    final byFirst = <String, List<Person>>{};
    for (final p in _active) {
      final full = p.name.toLowerCase();
      if (full.contains(' ') && t.contains(full)) {
        out.add(p);
        continue;
      }
      final f = p.firstName.toLowerCase();
      if (f.length > 2 && RegExp('[^a-z]${RegExp.escape(f)}[^a-z]').hasMatch(t)) byFirst.putIfAbsent(f, () => []).add(p);
    }
    for (final list in byFirst.values) {
      if (list.any(out.contains)) continue;
      list.sort((a, b) => a.ring.compareTo(b.ring));
      out.add(list.first);
    }
    return out.take(8).toList();
  }

  Future<void> _send([String? q]) async {
    final text = (q ?? _input.text).trim();
    if (text.isEmpty || _asking) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _asking = true;
      _chat.add(_Msg('user', text));
      _input.clear();
    });
    try {
      final history = [
        for (final m in _chat.length > 12 ? _chat.sublist(_chat.length - 12) : _chat) {'role': m.role, 'content': m.text}
      ];
      final answer = await Repo.chat(history);
      _chat.add(_Msg('assistant', answer.isEmpty ? 'No answer.' : answer, _mentioned(answer)));
    } catch (e) {
      _chat.add(_Msg('assistant', 'Claude could not answer right now. $e'));
    }
    if (mounted) setState(() => _asking = false);
  }

  Future<void> _tag() async {
    setState(() => _tagging = true);
    try {
      final n = await Repo.tagRoles();
      await _store.load();
      if (mounted) toast(context, 'Tagged $n people.');
    } catch (e) {
      if (mounted) toast(context, 'Claude could not tag right now: $e');
    }
    if (mounted) setState(() => _tagging = false);
  }

  void _openPlan() => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Relationship Action Plan')),
            body: const MissionScreen(),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final act = _active;
        final warm = act.where((p) => p.warmth == 'warm').length;
        final cold = act.where((p) => p.warmth == 'cold' && p.ring > 0).length;
        final tagged = _store.people.where((p) => p.roles.isNotEmpty).length;
        final counts = [for (final r in roles) act.where((p) => rolesOf(p).contains(r.id)).toList()];
        final focus = List.generate(roles.length, (i) => i)
          ..sort((a, b) {
            final ca = counts[a].length / roles[a].target, cb = counts[b].length / roles[b].target;
            return ca != cb ? ca.compareTo(cb) : (roles[b].target - counts[b].length).compareTo(roles[a].target - counts[a].length);
          });
        return ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          children: [
            const Text('Who you have, who your goals need, and who to reach next.',
                style: TextStyle(color: Glow.mist, fontSize: 13.5, height: 1.4)),
            const SizedBox(height: 14),
            Row(children: [
              _Kpi('${act.length}', 'people'),
              _Kpi(act.isEmpty ? '0%' : '${(warm / act.length * 100).round()}%', 'in touch'),
              _Kpi('$cold', 'gone cold'),
              _Kpi('${_store.board.length}', 'lifeline'),
            ]),
            const SizedBox(height: 14),
            _chatCard(),
            const SizedBox(height: 12),
            _GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(_power ? 'Your power map' : 'Your life circles',
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                  ),
                  _Segment(value: _power, onChanged: (v) => setState(() => _power = v)),
                ]),
                const SizedBox(height: 4),
                Text(
                  _power
                      ? 'Who you can help, and who can help you grow. The dashed web is your aim for 2027.'
                      : 'Each spoke is a circle of your life. Brighter means more people you are in touch with.',
                  style: const TextStyle(color: Glow.mist, fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 8),
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: CustomPaint(
                    painter: _power
                        ? _SpiderPainter(
                            labels: [for (final r in roles) r.short],
                            values: [for (var i = 0; i < roles.length; i++) math.min(1.0, counts[i].length / roles[i].target)],
                            showTarget: true,
                          )
                        : _SpiderPainter(
                            labels: [for (final s in slices) s.label.replaceAll('Bosses & ', '')],
                            values: _lifeValues(act),
                            showTarget: false,
                          ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const _Legend(dashed: false, text: 'You have'),
                  if (_power) ...[const SizedBox(width: 16), const _Legend(dashed: true, text: 'Your 2027 aim')],
                ]),
                if (_power) ...[
                  const SizedBox(height: 10),
                  Text(_baseLine(act), style: const TextStyle(color: Glow.mist, fontSize: 12.5, height: 1.45)),
                  if (tagged < _store.people.length / 2) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _tagging || _store.demo ? null : _tag,
                        child: Text(_tagging ? 'Claude is tagging…' : 'Tag everyone\'s role with Claude'),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text('Right now only mentors, builders and industry people count.',
                        style: TextStyle(color: Glow.dim, fontSize: 12)),
                  ],
                ],
              ]),
            ),
            if (_power) ...[
              const SizedBox(height: 22),
              const Label('Focus next'),
              const SizedBox(height: 8),
              for (final i in focus.take(3)) _focusCard(roles[i], counts[i]),
            ],
            const SizedBox(height: 22),
            const Label('Who you have, by circle'),
            const SizedBox(height: 8),
            _GlassCard(child: _bars(act)),
            const SizedBox(height: 22),
            _GlassCard(
              onTap: _openPlan,
              child: const Row(children: [
                Icon(Icons.flag_rounded, color: Glow.gold),
                SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Relationship Action Plan', style: TextStyle(fontWeight: FontWeight.w600)),
                    SizedBox(height: 2),
                    Text('Your goals, who can help with each, and your lifeline.',
                        style: TextStyle(color: Glow.mist, fontSize: 12.5)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: Glow.mist),
              ]),
            ),
          ],
        );
      },
    );
  }

  List<double> _lifeValues(List<Person> act) {
    final have = [for (final s in slices) act.where((p) => p.slice == s.id && p.warmth != 'cold').length.toDouble()];
    final max = have.fold<double>(1, math.max);
    return [for (final h in have) h / max];
  }

  String _baseLine(List<Person> act) {
    final us = act.where((p) => p.lng != null && p.lng! < -50).toList();
    final india = act.where((p) => p.lat != null && p.lat! > 6 && p.lat! < 37 && (p.lng ?? 0) > 68 && (p.lng ?? 0) < 98).length;
    final usPeers = us.where((p) => rolesOf(p).contains('peer') || (p.roles.isEmpty && (p.slice == 'friends' || p.slice == 'childhood'))).length;
    return 'Your base today: $india people in India, ${us.length} in the US'
        '${us.isEmpty ? '' : ', and $usPeers of those US people are students or peers'}.';
  }

  Widget _chatCard() {
    const sug = ['Who should I call this week?', 'Who can help me get into healthcare consulting?', 'Who have I lost touch with?'];
    return _GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Ask Butterflies', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
              SizedBox(height: 2),
              Text('Claude knows your people and goals', style: TextStyle(color: Glow.mist, fontSize: 12.5)),
            ]),
          ),
          if (_chat.isNotEmpty) TextButton(onPressed: () => setState(_chat.clear), child: const Text('Clear')),
        ]),
        const SizedBox(height: 10),
        if (_chat.isEmpty)
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in sug) ActionChip(label: Text(s, style: const TextStyle(fontSize: 13)), onPressed: () => _send(s)),
          ])
        else
          for (final m in _chat) _bubble(m),
        if (_asking)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Claude is looking through your people…', style: TextStyle(color: Glow.mist, fontSize: 13)),
          ),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: TextField(
              controller: _input,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              style: const TextStyle(fontSize: 16),
              decoration: const InputDecoration(hintText: 'Ask about your people', isDense: true),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(onPressed: _asking ? null : () => _send(), child: const Text('Send')),
        ]),
      ]),
    );
  }

  Widget _bubble(_Msg m) {
    final me = m.role == 'user';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 320),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: me ? Glow.gold : Glow.glass,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(me ? 16 : 5),
              bottomRight: Radius.circular(me ? 5 : 16),
            ),
            border: me ? null : Border.all(color: Glow.line),
          ),
          child: SelectableText(m.text, style: TextStyle(color: me ? Glow.goldInk : Glow.ink, fontSize: 14, height: 1.45)),
        ),
        if (m.people.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final p in m.people) ActionChip(label: Text(p.firstName), onPressed: () => showPersonSheet(context, p)),
          ]),
        ],
      ]),
    );
  }

  Widget _focusCard(Role r, List<Person> have) {
    final gap = math.max(0, r.target - have.length);
    final cov = math.min(1.0, have.length / r.target);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('${have.length} of ${r.target} · need $gap more',
                    style: const TextStyle(color: Glow.mist, fontSize: 12.5, fontFeatures: [FontFeature.tabularFigures()])),
              ]),
            ),
            SizedBox(
              width: 64,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(value: cov, minHeight: 6, color: Glow.gold, backgroundColor: Glow.line),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          Text(r.why, style: const TextStyle(color: Glow.haze, fontSize: 13.5, height: 1.45)),
          const SizedBox(height: 8),
          _kv('Give first', r.giveFirst),
          const SizedBox(height: 6),
          _kv('Where', r.where),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () {
              _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: const Cubic(0.23, 1, 0.32, 1));
              _send('I need more ${r.label.toLowerCase()}. Who in my list could introduce me to one, and what should I give first? Three names max.');
            },
            child: const Text('Ask who can introduce me'),
          ),
        ]),
      ),
    );
  }

  Widget _kv(String k, String v) => Text.rich(
        TextSpan(children: [
          TextSpan(text: '$k: ', style: const TextStyle(color: Glow.gold)),
          TextSpan(text: v),
        ]),
        style: const TextStyle(color: Glow.haze, fontSize: 12.5, height: 1.45),
      );

  Widget _bars(List<Person> act) {
    final rows = [
      for (final s in slices)
        (
          s.label.replaceAll('Bosses & ', ''),
          act.where((p) => p.slice == s.id && p.warmth == 'warm').length,
          act.where((p) => p.slice == s.id && p.warmth == 'cooling').length,
          act.where((p) => p.slice == s.id && p.warmth == 'cold').length,
        )
    ];
    final max = rows.fold<int>(1, (m, r) => math.max(m, r.$2 + r.$3 + r.$4));
    const warm = Color(0xFFEAF7FF), cooling = Color(0xFF7FB8E6), cold = Color(0xFF4A7194);
    return Column(children: [
      const Row(children: [
        _Dot(warm, 'in touch'),
        SizedBox(width: 14),
        _Dot(cooling, 'cooling'),
        SizedBox(width: 14),
        _Dot(cold, 'gone cold'),
      ]),
      const SizedBox(height: 10),
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(width: 84, child: Text(r.$1, style: const TextStyle(color: Glow.haze, fontSize: 12.5), overflow: TextOverflow.ellipsis)),
            Expanded(
              child: LayoutBuilder(builder: (context, c) {
                final total = r.$2 + r.$3 + r.$4;
                final w = (c.maxWidth - 30) * total / max;
                return Row(children: [
                  SizedBox(
                    width: math.max(total == 0 ? 0.0 : 4.0, w),
                    height: 12,
                    child: Row(children: [
                      if (r.$2 > 0) Expanded(flex: r.$2, child: Container(color: warm)),
                      if (r.$2 > 0 && r.$3 + r.$4 > 0) const SizedBox(width: 2),
                      if (r.$3 > 0) Expanded(flex: r.$3, child: Container(color: cooling)),
                      if (r.$3 > 0 && r.$4 > 0) const SizedBox(width: 2),
                      if (r.$4 > 0)
                        Expanded(
                          flex: r.$4,
                          child: Container(
                            decoration: const BoxDecoration(
                              color: cold,
                              borderRadius: BorderRadius.horizontal(right: Radius.circular(4)),
                            ),
                          ),
                        ),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Text('$total', style: const TextStyle(color: Glow.mist, fontSize: 12, fontFeatures: [FontFeature.tabularFigures()])),
                ]);
              }),
            ),
          ]),
        ),
    ]);
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi(this.value, this.label);
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: Glow.glass,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Glow.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()])),
            Text(label, style: const TextStyle(color: Glow.mist, fontSize: 11)),
          ]),
        ),
      );
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: Glow.glass,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Glow.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.all(14), child: child)),
      );
}

class _Segment extends StatelessWidget {
  const _Segment({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) {
    Widget item(String t, bool v) => GestureDetector(
          onTap: () => onChanged(v),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: const Cubic(0.23, 1, 0.32, 1),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: value == v ? const Color(0x1FFFFFFF) : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(t, style: TextStyle(fontSize: 13, color: value == v ? Glow.ink : Glow.mist, fontWeight: FontWeight.w500)),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: Glow.bg2, borderRadius: BorderRadius.circular(12), border: Border.all(color: Glow.line)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [item('Power', true), item('Life', false)]),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.dashed, required this.text});
  final bool dashed;
  final String text;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: dashed ? null : Glow.gold.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: dashed ? Glow.haze : Glow.gold, width: dashed ? 1 : 2),
          ),
        ),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(color: Glow.mist, fontSize: 12)),
      ]);
}

class _Dot extends StatelessWidget {
  const _Dot(this.color, this.text);
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(color: Glow.mist, fontSize: 12)),
      ]);
}

/// The spider web: concentric rings, one spoke per category, your shape in blue,
/// and (on the power map) a dashed web for where you want to be.
class _SpiderPainter extends CustomPainter {
  _SpiderPainter({required this.labels, required this.values, required this.showTarget});
  final List<String> labels;
  final List<double> values;
  final bool showTarget;

  @override
  void paint(Canvas canvas, Size size) {
    final n = labels.length;
    final c = Offset(size.width / 2, size.height / 2 + 4);
    final r = math.min(size.width * 0.32, size.height * 0.40);
    Offset pt(int i, double f) {
      final a = -math.pi / 2 + i * 2 * math.pi / n;
      return c + Offset(math.cos(a), math.sin(a)) * (r * f);
    }

    Path poly(List<double> fs) {
      final p = Path();
      for (var i = 0; i < n; i++) {
        final o = pt(i, math.max(0.04, fs[i]));
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      return p..close();
    }

    final web = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x17FFFFFF);
    for (final f in const [0.25, 0.5, 0.75]) {
      canvas.drawPath(poly(List.filled(n, f)), web);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(c, pt(i, 1), web);
    }
    if (showTarget) {
      _dashed(canvas, poly(List.filled(n, 1.0)), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xBFFFFFFF));
    } else {
      canvas.drawPath(poly(List.filled(n, 1.0)), web);
    }
    final shape = poly(values);
    canvas.drawPath(shape, Paint()..color = Glow.gold.withValues(alpha: 0.16));
    canvas.drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..color = Glow.gold);
    for (var i = 0; i < n; i++) {
      final o = pt(i, math.max(0.04, values[i]));
      canvas.drawCircle(o, 4.5, Paint()..color = Glow.bg2);
      canvas.drawCircle(o, 3, Paint()..color = Glow.gold);
    }
    for (var i = 0; i < n; i++) {
      final o = pt(i, 1.16);
      final tp = TextPainter(
        text: TextSpan(text: labels[i], style: const TextStyle(color: Glow.mist, fontSize: 10.5, fontWeight: FontWeight.w500)),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = (o.dx - c.dx).abs() < 8 ? -tp.width / 2 : (o.dx > c.dx ? 0.0 : -tp.width);
      tp.paint(canvas, Offset(o.dx + dx, o.dy - tp.height / 2));
    }
  }

  void _dashed(Canvas canvas, Path path, Paint paint) {
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), paint);
        d += 8;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SpiderPainter old) => old.values != values || old.showTarget != showTarget;
}
