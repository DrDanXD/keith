import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/repo.dart';
import '../data/store.dart';
import '../models/person.dart';
import '../theme.dart';
import '../widgets.dart';

const draftKinds = {
  'ping': 'Hello',
  'update': 'Life update',
  'followup': 'Thank you',
  'occasion': 'Wish',
};

/// Opens the Claude draft sheet for one person.
Future<void> showDraft(BuildContext context, Person person,
    {String kind = 'ping', String? occasion, Person? introTo}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Glow.bg2,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => DraftSheet(person: person, kind: kind, occasion: occasion, introTo: introTo),
  );
}

/// Claude writes a short message. You edit it, then send it yourself.
class DraftSheet extends StatefulWidget {
  const DraftSheet({super.key, required this.person, this.kind = 'ping', this.occasion, this.introTo});
  final Person person;
  final String kind;
  final String? occasion;
  final Person? introTo;
  @override
  State<DraftSheet> createState() => _DraftSheetState();
}

class _DraftSheetState extends State<DraftSheet> {
  final _text = TextEditingController();
  late String _kind = widget.introTo != null ? 'intro' : (widget.occasion != null ? 'occasion' : widget.kind);
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _make();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _make() async {
    setState(() => _busy = true);
    try {
      _text.text = await Repo.draft(
        widget.person,
        kind: _kind,
        occasion: _kind == 'occasion' ? (widget.occasion ?? 'a special day') : null,
        aboutMe: Store.instance.aboutMe,
        other: widget.introTo,
      );
    } catch (e) {
      _text.text = '';
      if (mounted) toast(context, 'Claude could not draft: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  String? get _phone {
    final digits = widget.person.contact.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.length >= 8 ? digits : null;
  }

  Future<void> _whatsapp() async {
    final msg = Uri.encodeComponent(_text.text);
    final uri = Uri.parse(_phone != null ? 'https://wa.me/$_phone?text=$msg' : 'https://wa.me/?text=$msg');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
    // Sending a message counts as one of the three modes.
    final p = widget.person;
    if (p.id != null) {
      await Repo.addMode(p, 'text');
      await Repo.logTouch(p.id!, kind: _kind == 'followup' ? 'followup' : 'ping');
      await Store.instance.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final intro = widget.introTo;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Label(
            intro != null ? 'Intro: ${widget.person.firstName} and ${intro.firstName}' : 'To ${widget.person.firstName}',
            color: Glow.gold,
          ),
          if (intro == null) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              for (final k in draftKinds.entries)
                if (k.key != 'occasion' || widget.occasion != null)
                  ChoiceChip(
                    label: Text(k.value),
                    selected: _kind == k.key,
                    showCheckmark: false,
                    onSelected: _busy
                        ? null
                        : (_) {
                            setState(() => _kind = k.key);
                            _make();
                          },
                  ),
            ]),
            if (_kind == 'update' && Store.instance.aboutMe.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Tip: add "What I am up to" in Settings so updates are specific.',
                    style: TextStyle(color: Glow.mist, fontSize: 12)),
              ),
          ],
          const SizedBox(height: 12),
          _busy
              ? const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()))
              : TextField(controller: _text, maxLines: 7, minLines: 4, style: const TextStyle(height: 1.45)),
          const SizedBox(height: 14),
          Row(children: [
            IconButton(
              tooltip: 'Another one',
              onPressed: _busy ? null : _make,
              icon: const Icon(Icons.refresh_rounded, color: Glow.haze),
            ),
            IconButton(
              tooltip: 'Copy',
              onPressed: _busy
                  ? null
                  : () {
                      Clipboard.setData(ClipboardData(text: _text.text));
                      toast(context, 'Copied.');
                    },
              icon: const Icon(Icons.copy_rounded, color: Glow.haze),
            ),
            const Spacer(),
            FilledButton(onPressed: _busy ? null : _whatsapp, child: const Text('WhatsApp')),
          ]),
        ],
      ),
    );
  }
}
