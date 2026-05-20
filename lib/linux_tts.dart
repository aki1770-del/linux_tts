/// Offline, on-device text-to-speech for embedded Linux, with no Flutter
/// dependency.
///
/// `linux_tts` provides a small [TtsEngine] abstraction with a `spd-say`
/// (speech-dispatcher) backed [LinuxTtsEngine] for Linux and a silent
/// [NoOpTtsEngine] fallback for other targets. It is extracted from SNGNav's
/// `voice_guidance` package (aki1770-del), where the same engine drives
/// in-vehicle voice guidance in production.
///
/// All speech is **advisory**: do not wire this as a safety-actuator.
library;

export 'src/linux_tts_engine_public.dart';
export 'src/noop_tts_engine.dart';
export 'src/tts_engine.dart';
export 'src/tts_unavailable_exception.dart';
