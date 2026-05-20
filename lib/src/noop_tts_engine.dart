/// Silent TTS implementation for tests and headless environments.
library;

import 'dart:collection';

import 'tts_engine.dart';

/// A [TtsEngine] that records spoken text but produces no audio.
///
/// Used as the graceful-degrade fallback on non-Linux platforms (via the
/// conditional export in `linux_tts.dart`) and as a test double: inspect
/// [spokenTexts] to assert what would have been spoken.
class NoOpTtsEngine implements TtsEngine {
  bool _disposed = false;
  String _languageTag = 'ja-JP';
  double _volume = 1.0;
  double _speechRate = 1.0;
  final List<String> _spokenTexts = <String>[];

  /// The most recently set BCP-47 language tag.
  String get languageTag => _languageTag;

  /// The most recently set normalized volume.
  double get volume => _volume;

  /// The most recently set normalized speech rate.
  double get speechRate => _speechRate;

  /// An immutable view of every non-empty text passed to [speak].
  UnmodifiableListView<String> get spokenTexts =>
      UnmodifiableListView<String>(_spokenTexts);

  @override
  Future<bool> isAvailable() async => !_disposed;

  @override
  Future<void> setLanguage(String languageTag) async {
    if (_disposed) return;
    _languageTag = languageTag;
  }

  @override
  Future<void> setVolume(double volume) async {
    if (_disposed) return;
    _volume = volume.clamp(0.0, 1.0).toDouble();
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    if (_disposed) return;
    _speechRate = rate.clamp(0.0, 2.0).toDouble();
  }

  @override
  Future<void> speak(String text) async {
    if (_disposed) return;
    if (text.trim().isEmpty) return;
    _spokenTexts.add(text);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {
    _disposed = true;
    _spokenTexts.clear();
  }
}
