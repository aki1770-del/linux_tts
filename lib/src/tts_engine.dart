/// Abstract text-to-speech engine.
///
/// Extracted from SNGNav's `voice_guidance` package (aki1770-del) so the
/// abstraction can be reused by any embedded-Linux / pure-Dart consumer that
/// needs offline, on-device speech output without a Flutter dependency.
library;

/// A text-to-speech engine.
///
/// Implementations may speak through a local synthesizer (see
/// [LinuxTtsEngine], which drives `spd-say` / speech-dispatcher) or do nothing
/// (see [NoOpTtsEngine], used in tests and headless environments).
///
/// All speech is **advisory**. This abstraction must not be wired as a
/// safety-actuator or treated as a control-class signal; it announces, it does
/// not actuate.
abstract class TtsEngine {
  /// Returns true if this engine can serve speech requests.
  Future<bool> isAvailable();

  /// Sets a BCP-47 language tag such as `ja-JP` or `en-US`.
  Future<void> setLanguage(String languageTag);

  /// Sets normalized output volume in `[0.0, 1.0]`.
  Future<void> setVolume(double volume);

  /// Sets normalized speaking rate. Engines map this onto their own
  /// rate scale; the default base rate is `1.0` (engine-default).
  /// Implementations clamp the value to a sensible per-engine range.
  ///
  /// **Driver-facing rationale**: a Japanese announcer's standard
  /// pace is too fast for an older rural driver and a foreign-tourist
  /// driver in unexpected snow; per-profile rate lets each driver
  /// hear the line at a pace they can act on.
  Future<void> setSpeechRate(double rate);

  /// Speaks the provided text.
  Future<void> speak(String text);

  /// Stops any in-progress speech.
  Future<void> stop();

  /// Releases engine resources.
  Future<void> dispose();
}
