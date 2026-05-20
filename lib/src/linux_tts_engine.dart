/// Linux TTS implementation backed by `spd-say` (speech-dispatcher).
///
/// Extracted from SNGNav's `voice_guidance` package (aki1770-del). The
/// subprocess path is the in-production engine that drives SNGNav voice
/// guidance on Linux; it is offline / on-device (speech-dispatcher synthesizes
/// locally via eSpeak-NG or another module), so it survives the compound
/// failure scenario (no network, no GPS) the package targets.
library;

import 'dart:async';
import 'dart:io';

import 'tts_engine.dart';
import 'tts_unavailable_exception.dart';

/// Signature for the injectable `Process.run` used by [LinuxTtsEngine].
typedef LinuxProcessRun =
    Future<ProcessResult> Function(String executable, List<String> arguments);

/// Signature for the injectable `Process.start` used by [LinuxTtsEngine].
typedef LinuxProcessStart =
    Future<Process> Function(String executable, List<String> arguments);

/// Signature for resolving the speech executable to an absolute path (or
/// `null` when it is not installed). Injectable so tests need no real binary.
typedef LinuxExecutableResolver = String? Function(String executable);

/// Linux TTS implementation backed by `spd-say`.
///
/// All process interaction is injectable ([runProcess] / [startProcess] /
/// [resolveExecutable]) so the engine is unit-testable in CI with no
/// speech-dispatcher daemon present.
///
/// Degradation: when the backend is absent, [speak] and [stop] are silent
/// no-ops — a missing daemon must never crash the consuming UI. Callers that
/// require speech should gate on [isAvailable] or call [ensureAvailable],
/// which throws a typed [TtsUnavailableException].
class LinuxTtsEngine implements TtsEngine {
  /// Creates an engine.
  ///
  /// [executable] is the speech command (default `spd-say`). The `Process`
  /// hooks and [resolveExecutable] default to real implementations and are
  /// overridden in tests.
  LinuxTtsEngine({
    String executable = 'spd-say',
    LinuxProcessRun? runProcess,
    LinuxProcessStart? startProcess,
    LinuxExecutableResolver? resolveExecutable,
  }) : _executable = executable,
       _runProcess = runProcess ?? Process.run,
       _startProcess = startProcess ?? Process.start,
       _resolveExecutable = resolveExecutable ?? _defaultResolveExecutable;

  final String _executable;
  final LinuxProcessRun _runProcess;
  final LinuxProcessStart _startProcess;
  final LinuxExecutableResolver _resolveExecutable;

  bool _disposed = false;
  String _languageCode = 'en';
  double _volume = 1.0;
  double _speechRate = 1.0;
  Process? _activeProcess;
  String? _resolvedExecutable;

  static String? _defaultResolveExecutable(String executable) {
    return executable;
  }

  @override
  Future<bool> isAvailable() async {
    if (_disposed) return false;

    final resolved = _resolvedExecutable ?? _resolveExecutable(_executable);
    if (resolved == null || resolved.isEmpty) {
      _resolvedExecutable = null;
      return false;
    }

    _resolvedExecutable = resolved;
    return true;
  }

  /// Throws [TtsUnavailableException] when the backend cannot be reached.
  ///
  /// Use this when speech is required (e.g. a life-critical audio channel) and
  /// silent degradation is not acceptable.
  Future<void> ensureAvailable() async {
    if (!await isAvailable()) {
      throw TtsUnavailableException(
        '`$_executable` (speech-dispatcher) is not available. Install '
        'speech-dispatcher and ensure the daemon is reachable. '
        'On Debian/Ubuntu: `apt install speech-dispatcher`.',
        executable: _executable,
      );
    }
  }

  @override
  Future<void> setLanguage(String languageTag) async {
    if (_disposed) return;
    _languageCode = _normalizeLanguageTag(languageTag);
  }

  @override
  Future<void> setVolume(double volume) async {
    if (_disposed) return;
    _volume = volume.clamp(0.0, 1.0).toDouble();
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    if (_disposed) return;
    // Speech-Dispatcher rate range is roughly -100 .. +100; we keep
    // the normalized rate locally and translate at speak() time.
    _speechRate = rate.clamp(0.25, 2.0).toDouble();
  }

  @override
  Future<void> speak(String text) async {
    if (_disposed) return;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final executable = await _resolveAvailableExecutable();
    if (executable == null) return;

    await _stopActiveProcess();

    try {
      final process = await _startProcess(executable, [
        '--application-name',
        'linux_tts',
        '--connection-name',
        'linux_tts',
        '--priority',
        'important',
        '--language',
        _languageCode,
        '--volume',
        _toSpeechDispatcherVolume(_volume).toString(),
        '--rate',
        _toSpeechDispatcherRate(_speechRate).toString(),
        trimmed,
      ]);
      _activeProcess = process;
      unawaited(
        process.exitCode.then((_) {
          if (identical(_activeProcess, process)) {
            _activeProcess = null;
          }
        }),
      );
    } on ProcessException {
      _resolvedExecutable = null;
    }
  }

  @override
  Future<void> stop() async {
    if (_disposed) return;
    final executable = await _resolveAvailableExecutable();
    await _stopActiveProcess();
    if (executable == null) return;

    try {
      await _runProcess(executable, const ['--stop']);
    } on ProcessException {
      _resolvedExecutable = null;
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    await stop();
    _disposed = true;
  }

  Future<String?> _resolveAvailableExecutable() async {
    if (!await isAvailable()) return null;
    return _resolvedExecutable;
  }

  Future<void> _stopActiveProcess() async {
    final process = _activeProcess;
    _activeProcess = null;
    if (process == null) return;

    process.kill(ProcessSignal.sigterm);
    try {
      await process.exitCode.timeout(const Duration(milliseconds: 250));
    } on TimeoutException {
      process.kill(ProcessSignal.sigkill);
    } catch (_) {
      // Ignore process lifecycle failures while tearing down speech requests.
    }
  }

  static String _normalizeLanguageTag(String languageTag) {
    final trimmed = languageTag.trim();
    if (trimmed.isEmpty) return 'en';
    return trimmed.split(RegExp('[-_]')).first.toLowerCase();
  }

  static int _toSpeechDispatcherVolume(double normalizedVolume) {
    final clamped = normalizedVolume.clamp(0.0, 1.0).toDouble();
    return ((clamped * 200) - 100).round();
  }

  /// Maps a normalized speaking rate (0.25 .. 2.0; 1.0 == base) onto
  /// Speech-Dispatcher's `-100 .. +100` rate scale where 0 == base.
  /// Slower-than-base rates produce negative values; faster produce
  /// positive.
  static int _toSpeechDispatcherRate(double normalizedRate) {
    final clamped = normalizedRate.clamp(0.25, 2.0).toDouble();
    // 0.25 -> -100; 1.0 -> 0; 2.0 -> +100.
    if (clamped <= 1.0) {
      // Linear from 0.25..1.0 mapping to -100..0.
      return (((clamped - 1.0) / 0.75) * 100).round();
    }
    // Linear from 1.0..2.0 mapping to 0..+100.
    return (((clamped - 1.0) / 1.0) * 100).round();
  }
}
