import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Listens for as long as you talk. Never speaks back.
/// Phones cut a listening session after about a minute, so we quietly
/// start a new one and keep adding to the same transcript.
class Ear extends ChangeNotifier {
  final _stt = SpeechToText();
  bool _inited = false;
  bool available = false;
  bool wantOn = false;
  String committed = '';
  String partial = '';
  String? error;
  Timer? _restart;

  String get text => [committed, partial].where((s) => s.trim().isNotEmpty).join(' ').trim();
  bool get isListening => wantOn;

  Future<bool> init() async {
    if (_inited) return available;
    _inited = true;
    try {
      available = await _stt.initialize(onStatus: _onStatus, onError: _onError);
    } catch (e) {
      available = false;
      error = 'Speech is not available on this phone.';
    }
    notifyListeners();
    return available;
  }

  Future<void> start() async {
    if (!await init()) {
      error ??= 'Allow the microphone and speech recognition in Settings.';
      notifyListeners();
      return;
    }
    wantOn = true;
    error = null;
    notifyListeners();
    await _listen();
  }

  Future<void> _listen() async {
    if (!wantOn) return;
    partial = '';
    try {
      await _stt.listen(
        onResult: _onResult,
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: false,
          autoPunctuation: true,
          listenFor: const Duration(minutes: 10),
          pauseFor: const Duration(seconds: 30),
        ),
      );
    } catch (e) {
      _scheduleRestart();
    }
  }

  void _onResult(SpeechRecognitionResult r) {
    if (r.finalResult) {
      if (r.recognizedWords.trim().isNotEmpty) {
        committed = [committed, r.recognizedWords.trim()].where((s) => s.isNotEmpty).join(' ');
      }
      partial = '';
    } else {
      partial = r.recognizedWords;
    }
    notifyListeners();
  }

  void _onStatus(String status) {
    if ((status == 'done' || status == 'notListening') && wantOn) {
      _commitPartial();
      _scheduleRestart();
    }
  }

  void _onError(SpeechRecognitionError e) {
    // "no match" and timeouts are normal pauses. Keep going.
    if (wantOn) {
      _commitPartial();
      _scheduleRestart();
    }
  }

  void _commitPartial() {
    if (partial.trim().isNotEmpty) {
      committed = [committed, partial.trim()].where((s) => s.isNotEmpty).join(' ');
      partial = '';
      notifyListeners();
    }
  }

  void _scheduleRestart() {
    _restart?.cancel();
    _restart = Timer(const Duration(milliseconds: 400), () {
      if (wantOn && !_stt.isListening) _listen();
    });
  }

  Future<void> stop() async {
    wantOn = false;
    _restart?.cancel();
    await _stt.stop();
    _commitPartial();
    notifyListeners();
  }

  /// Lets you fix the transcript by typing.
  void setText(String t) {
    committed = t;
    partial = '';
  }

  void clear() {
    committed = '';
    partial = '';
    notifyListeners();
  }

  @override
  void dispose() {
    _restart?.cancel();
    _stt.cancel();
    super.dispose();
  }
}
