import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

/// Pitch of every letter, C being 0.
const _letters = {
  'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11, //
};

/// What each way to write an accidental adds.
const _accidentals = {
  '': 0,
  '#': 1,
  'b': 11,
  '♯': 1,
  '♭': 11,
  '##': 2,
  'bb': 10,
};

/// Note names that are not a letter and an accidental sign.
const _namedPitches = {
  'Cis': 1, 'Dis': 3, 'Eis': 5, 'Fis': 6, 'Gis': 8, 'Ais': 10, //
  'Ces': 11, 'Des': 1, 'Es': 3, 'Ees': 3, 'Fes': 4, 'Ges': 6, //
  'As': 8, 'Aes': 8, 'Bes': 10, 'H': 11, 'Hb': 10, //
};

const _qualities = [
  '', 'm', 'mi', 'min', '-', '7', 'm7', 'mi7', 'maj7', 'M7', 'ma7', '^7', //
  'dim', 'dim7', '0', 'o7', '°', 'ø7', 'h7', 'm7b5', 'aug', '+', '+7', //
  '6', 'm6', '69', '6/9', '9', 'm9', '11', '13', 'add9', 'madd9', //
  'sus', 'sus2', 'sus4', '7sus4', '7b9', '7#9', '7#5', '7(b9)', 'b5', //
  '#5', '5', 'm(maj7)', 'mmaj7', '7alt', 'Δ7', 'no3', '(add9)', //
];

/// The pitches a test expects, worked out here so that a mistake of the
/// library cannot hide behind the same mistake in its test.
Map<String, int> _pitches() => {
      for (final letter in _letters.entries)
        for (final accidental in _accidentals.entries)
          '${letter.key}${accidental.key}':
              (letter.value + accidental.value) % 12,
      ..._namedPitches,
    };

void main() {
  group('Chord.transpose', () {
    late Map<String, int> pitches;

    setUp(() {
      pitches = _pitches();
    });

    /// Calls [check] for both spellings and every shift within an octave.
    void forEachShift(
      void Function(int shift, AccidentalPreference accidentals) check,
    ) {
      for (final accidentals in AccidentalPreference.values) {
        for (var shift = -11; shift <= 11; shift++) {
          check(shift, accidentals);
        }
      }
    }

    test('moves every root to the right pitch and keeps the rest', () {
      final failures = <String>[];
      forEachShift((shift, accidentals) {
        for (final root in pitches.entries) {
          for (final quality in _qualities) {
            final name = '${root.key}$quality';
            // An accidental after a bare letter belongs to the letter.
            if (_joins(root.key, quality)) continue;
            final moved = Chord.tryParse(name)
                ?.transpose(shift, accidentals: accidentals);
            final suffix = moved == null
                ? null
                : [quality, '($quality)'].firstWhere(
                    moved.raw.endsWith,
                    orElse: () => '?',
                  );
            final note = moved?.raw
                .substring(0, moved.raw.length - (suffix?.length ?? 0));
            if (pitches[note] != (root.value + shift) % 12) {
              failures.add('$name $shift $accidentals: ${moved?.raw}');
            }
          }
        }
      });
      expect(failures, isEmpty);
    });

    test('moves every bass to the right pitch', () {
      final failures = <String>[];
      forEachShift((shift, accidentals) {
        for (final root in pitches.entries) {
          for (final bass in pitches.entries) {
            for (final name in [
              '${root.key}m7/${bass.key}',
              '${root.key}/${bass.key.toLowerCase()}',
              '/${bass.key}',
            ]) {
              final moved = Chord.tryParse(name)
                  ?.transpose(shift, accidentals: accidentals);
              final parts = moved?.raw.split('/') ?? ['', ''];
              final low = parts.last;
              final note =
                  low.isEmpty ? low : low[0].toUpperCase() + low.substring(1);
              if (pitches[note] != (bass.value + shift) % 12) {
                failures.add('$name $shift $accidentals: ${moved?.raw}');
              }
            }
          }
        }
      });
      expect(failures, isEmpty);
    });

    test('gives a name that reads back as the same chord', () {
      final failures = <String>[];
      forEachShift((shift, accidentals) {
        for (final root in pitches.keys) {
          for (final quality in _qualities) {
            final moved = Chord.tryParse('$root$quality/$root')
                ?.transpose(shift, accidentals: accidentals);
            if (moved == null || Chord.tryParse(moved.raw) != moved) {
              failures.add('$root$quality $shift: ${moved?.raw}');
            }
          }
        }
      });
      expect(failures, isEmpty);
    });
  });
}

/// Whether [root] and [quality] together read as another chord: `C` and `b5`
/// is C flat with a fifth, `C##` and `9` is C sharp with a sharp ninth.
bool _joins(String root, String quality) {
  final isDouble = root.endsWith('##') || root.endsWith('bb');
  if (isDouble) return quality.startsWith(RegExp('5|9|11|13'));
  return quality.startsWith(RegExp('[b#]')) &&
      (root.length == 1 || quality.startsWith(root[root.length - 1]));
}
