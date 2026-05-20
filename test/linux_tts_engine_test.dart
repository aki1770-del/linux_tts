import 'dart:io';

import 'package:linux_tts/src/linux_tts_engine.dart';
import 'package:linux_tts/src/tts_unavailable_exception.dart';
import 'package:test/test.dart';

/// Minimal fake [Process] so tests need no real `spd-say` daemon.
class _FakeProcess implements Process {
  final List<ProcessSignal> killSignals = <ProcessSignal>[];

  @override
  Future<int> get exitCode async => 0;

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    killSignals.add(signal);
    return true;
  }

  @override
  int get pid => 1;

  @override
  Stream<List<int>> get stderr => const Stream<List<int>>.empty();

  @override
  Stream<List<int>> get stdout => const Stream<List<int>>.empty();

  @override
  IOSink get stdin => throw UnimplementedError();
}

void main() {
  group('LinuxTtsEngine', () {
    late List<List<String>> startedCommands;
    late List<List<String>> runCommands;
    late _FakeProcess process;
    late LinuxTtsEngine engine;

    setUp(() {
      startedCommands = <List<String>>[];
      runCommands = <List<String>>[];
      process = _FakeProcess();

      engine = LinuxTtsEngine(
        resolveExecutable: (executable) => '/usr/bin/spd-say',
        runProcess: (executable, arguments) async {
          runCommands.add(<String>[executable, ...arguments]);
          return ProcessResult(1, 0, '', '');
        },
        startProcess: (executable, arguments) async {
          startedCommands.add(<String>[executable, ...arguments]);
          return process;
        },
      );
    });

    test('isAvailable returns true when executable resolves', () async {
      expect(await engine.isAvailable(), isTrue);
    });

    test('isAvailable returns false when executable is missing', () async {
      final missingEngine = LinuxTtsEngine(resolveExecutable: (_) => null);

      expect(await missingEngine.isAvailable(), isFalse);
    });

    test('ensureAvailable throws TtsUnavailableException when absent', () async {
      final missingEngine = LinuxTtsEngine(resolveExecutable: (_) => null);

      expect(
        () => missingEngine.ensureAvailable(),
        throwsA(isA<TtsUnavailableException>()),
      );
    });

    test('ensureAvailable does not throw when available', () async {
      await expectLater(engine.ensureAvailable(), completes);
    });

    test('speak starts spd-say with normalized language and volume', () async {
      await engine.setLanguage('ja-JP');
      await engine.setVolume(0.75);

      await engine.speak('右折です。');

      expect(startedCommands, hasLength(1));
      expect(startedCommands.single.first, '/usr/bin/spd-say');
      expect(
        startedCommands.single,
        containsAllInOrder(<String>[
          '--application-name',
          'linux_tts',
          '--connection-name',
          'linux_tts',
          '--priority',
          'important',
          '--language',
          'ja',
          '--volume',
          '50',
          '右折です。',
        ]),
      );
    });

    test('speak is a silent no-op when backend is absent', () async {
      final missingEngine = LinuxTtsEngine(
        resolveExecutable: (_) => null,
        startProcess: (executable, arguments) async {
          startedCommands.add(<String>[executable, ...arguments]);
          return process;
        },
      );

      await missingEngine.speak('ignored');

      expect(startedCommands, isEmpty);
    });

    test('speak ignores empty text', () async {
      await engine.speak('   ');

      expect(startedCommands, isEmpty);
    });

    test('stop terminates active process and requests dispatcher stop',
        () async {
      await engine.speak('左折です。');

      await engine.stop();

      expect(
        runCommands.any(
          (command) =>
              command.length == 2 &&
              command[0] == '/usr/bin/spd-say' &&
              command[1] == '--stop',
        ),
        isTrue,
      );
    });

    test('dispose stops speaking and ignores future requests', () async {
      await engine.speak('目的地です。');

      await engine.dispose();
      await engine.speak('ignored');

      expect(startedCommands, hasLength(1));
      expect(
        runCommands.any(
          (command) =>
              command.length == 2 &&
              command[0] == '/usr/bin/spd-say' &&
              command[1] == '--stop',
        ),
        isTrue,
      );
    });
  });
}
