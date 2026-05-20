/// Typed exception raised when a TTS backend cannot be reached.
library;

/// Thrown when a [TtsEngine] cannot serve speech because its native backend
/// is unavailable — for example when `spd-say` / speech-dispatcher is not
/// installed or the daemon is not running on the target.
///
/// Engines never throw this from the silent-degrade paths (`speak`/`stop`
/// tolerate an absent backend and become no-ops). It is provided so a consumer
/// that *requires* speech (e.g. a life-critical audio channel in a
/// vision-impaired-driver context) can fail loudly and remediate, rather than
/// silently shipping a mute vehicle:
///
/// ```dart
/// final engine = LinuxTtsEngine();
/// if (!await engine.isAvailable()) {
///   throw const TtsUnavailableException(
///     'speech-dispatcher (spd-say) not found; install speech-dispatcher.',
///   );
/// }
/// ```
class TtsUnavailableException implements Exception {
  /// Creates an exception describing why TTS is unavailable.
  const TtsUnavailableException(this.message, {this.executable});

  /// Human-readable explanation including remediation guidance.
  final String message;

  /// The backend executable that could not be resolved, when known
  /// (e.g. `spd-say`).
  final String? executable;

  @override
  String toString() {
    final exe = executable == null ? '' : ' (executable: $executable)';
    return 'TtsUnavailableException: $message$exe';
  }
}
