import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

void main() {
  group('transposeRoot', () {
    // Moving a name by an octave spells its pitch with a sharp or none, so
    // each expectation below is the pitch of the name on the left.
    void expectPitch(Map<String, String> names) {
      for (final MapEntry(key: name, value: pitch) in names.entries) {
        expect(transposeRoot(name, 12), equals(pitch), reason: name);
      }
    }

    test('reads the Dutch note names of the common notation', () {
      expectPitch({
        'Cis': 'C#',
        'Dis': 'D#',
        'Fis': 'F#',
        'Gis': 'G#',
        'Ais': 'A#',
        'Des': 'C#',
        'Es': 'D#',
        'Ees': 'D#',
        'Ges': 'F#',
        'As': 'G#',
        'Aes': 'G#',
        'Bes': 'A#',
      });
    });

    test('reads white keys that are written with an accidental', () {
      expectPitch({
        'Cb': 'B',
        'Fb': 'E',
        'E#': 'F',
        'B#': 'C',
        'Ces': 'B',
        'Fes': 'E',
        'Eis': 'F',
      });
    });

    test('reads double accidentals', () {
      expectPitch({
        'F##': 'G',
        'C##': 'D',
        'B##': 'C#',
        'Bbb': 'A',
        'Ebb': 'D',
        'Cbb': 'A#',
        'F♯♯': 'G',
        'B♭♭': 'A',
      });
    });

    test('reads the German H with an accidental', () {
      expectPitch({'H': 'B', 'Hb': 'A#', 'H#': 'C'});
    });

    test('keeps a lower case name in lower case', () {
      expect(transposeRoot('f', 2), equals('g'));
      expect(
        transposeRoot('a', 1, accidentals: AccidentalPreference.flats),
        equals('bb'),
      );
    });

    test('returns null for a text that is more than a note name', () {
      for (final text in ['', 'Bis', 'His', 'Asus', 'Cm', 'C#b', 'X', '#']) {
        expect(transposeRoot(text, 1), isNull, reason: text);
      }
    });
  });
}
