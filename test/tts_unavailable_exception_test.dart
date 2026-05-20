import 'package:linux_tts/linux_tts.dart';
import 'package:test/test.dart';

void main() {
  group('TtsUnavailableException', () {
    test('toString includes message', () {
      const e = TtsUnavailableException('backend missing');
      expect(e.toString(), contains('backend missing'));
    });

    test('toString includes executable when provided', () {
      const e = TtsUnavailableException('backend missing', executable: 'spd-say');
      expect(e.toString(), contains('spd-say'));
    });

    test('is an Exception', () {
      const e = TtsUnavailableException('x');
      expect(e, isA<Exception>());
    });
  });
}
