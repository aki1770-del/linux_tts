/// Non-IO fallback that keeps the [LinuxTtsEngine] API available on targets
/// without `dart:io` (e.g. web). Behaves as a silent [NoOpTtsEngine].
library;

import 'noop_tts_engine.dart';

/// Non-IO fallback: keeps the API available on unsupported targets by
/// degrading to the silent [NoOpTtsEngine].
class LinuxTtsEngine extends NoOpTtsEngine {}
