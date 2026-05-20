/// Conditionally exports the concrete [LinuxTtsEngine]: the real `spd-say`
/// engine where `dart:io` is available, a silent NoOp fallback otherwise.
library;

export 'linux_tts_engine_unsupported.dart'
    if (dart.library.io) 'linux_tts_engine.dart';
