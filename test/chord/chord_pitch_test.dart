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
final Map<String, int> _pitches = {
  for (final letter in _letters.entries)
    for (final accidental in _accidentals.entries)
      '${letter.key}${accidental.key}': (letter.value + accidental.value) % 12,
  ..._namedPitches,
};

/// Whether [root] and [quality] together read as another chord: `C` and `b5`
/// is C flat with a fifth, `C##` and `9` is C sharp with a sharp ninth.
bool _joins(String root, String quality) {
  final isDouble = root.endsWith('##') || root.endsWith('bb');
  if (isDouble) return quality.startsWith(RegExp('5|9|11|13'));
  return quality.startsWith(RegExp('[b#]')) &&
      (root.length == 1 || quality.startsWith(root[root.length - 1]));
}

/// Every shift within an octave, named by direction and in both spellings.
final List<(int, AccidentalPreference?)> _shifts = [
  for (final accidentals in [null, ...AccidentalPreference.values])
    for (var shift = -11; shift <= 11; shift++) (shift, accidentals),
];

/// The pitch of the note that [text] ends with after its `/`, in either case.
int? _bassPitch(String text) {
  final note = text.substring(text.lastIndexOf('/') + 1);
  return _pitches[note[0].toUpperCase() + note.substring(1)];
}

/// The pitch of the root of [chord], whose name ends with [quality].
int? _rootPitch(String chord, String quality) {
  for (final suffix in [quality, '($quality)']) {
    if (!chord.endsWith(suffix)) continue;
    return _pitches[chord.substring(0, chord.length - suffix.length)];
  }
  return null;
}

/// The chords [names] whose pitch after a shift is not the [before] one moved
/// by as much, or that do not parse. [pitchOf] reads the pitch from a name.
List<String> _wrongPitches(
  Iterable<String> names, {
  required int before,
  required int? Function(String name) pitchOf,
  String? key,
}) =>
    [
      for (final name in names)
        for (final (shift, accidentals) in _shifts)
          if (_moved(name, shift, accidentals, key) case final moved
              when moved == null || pitchOf(moved) != (before + shift) % 12)
            '$name $shift ${accidentals?.name} in $key: $moved',
    ];

String? _moved(
  String name,
  int shift,
  AccidentalPreference? accidentals,
  String? key,
) =>
    Chord.tryParse(name)
        ?.transpose(shift, accidentals: accidentals, key: key)
        .raw;

/// The chords [names] that do not read back as the same chord after a shift.
List<String> _changedByReading(Iterable<String> names) => [
      for (final name in names)
        for (final (shift, accidentals) in _shifts)
          if (Chord.tryParse(name)?.transpose(shift, accidentals: accidentals)
              case final moved
              when moved == null || Chord.tryParse(moved.raw) != moved)
            '$name $shift: ${moved?.raw}',
    ];

/// Every root with every quality that goes with it.
List<String> _wrongRoots() => [
      for (final MapEntry(key: root, value: pitch) in _pitches.entries)
        for (final quality in _qualities)
          if (!_joins(root, quality))
            ..._wrongPitches(
              ['$root$quality'],
              before: pitch,
              pitchOf: (name) => _rootPitch(name, quality),
            ),
    ];

/// A major and a minor key on every note with at most one accidental.
final List<String> _keys = [
  for (final letter in _letters.keys)
    for (final accidental in ['', '#', 'b']) ...[
      '$letter$accidental',
      '$letter${accidental}m',
    ],
];

/// Every root, plain and diminished, in every key.
List<String> _wrongRootsInKeys() => [
      for (final key in _keys)
        for (final MapEntry(key: root, value: pitch) in _pitches.entries)
          for (final quality in ['', 'dim'])
            ..._wrongPitches(
              ['$root$quality'],
              before: pitch,
              pitchOf: (name) => _rootPitch(name, quality),
              key: key,
            ),
    ];

/// Every bass in every key, alone and under a chord.
List<String> _wrongBassesInKeys() => [
      for (final key in _keys)
        for (final MapEntry(key: bass, value: pitch) in _pitches.entries)
          ..._wrongPitches(
            ['/$bass', 'C/$bass', 'Ebm/$bass', 'F#+/$bass'],
            before: pitch,
            pitchOf: _bassPitch,
            key: key,
          ),
    ];

/// The names that do not have their old pitch after a shift there and back.
List<String> _lostOnTheWayBack(String? key) => [
      for (final MapEntry(key: name, value: pitch) in _pitches.entries)
        for (final (shift, accidentals) in _shifts)
          if (_thereAndBack(name, shift, accidentals, key) case final back
              when _pitches[back] != pitch)
            '$name $shift in $key: $back',
    ];

String? _thereAndBack(
  String name,
  int shift,
  AccidentalPreference? accidentals,
  String? key,
) {
  final there = _moved(name, shift, accidentals, key);
  return there == null ? null : _moved(there, -shift, accidentals, null);
}

/// Every bass under every root, and without one.
List<String> _wrongBasses() => [
      for (final MapEntry(key: bass, value: pitch) in _pitches.entries)
        ..._wrongPitches(
          [
            '/$bass',
            for (final root in _pitches.keys) ...[
              '${root}m7/$bass',
              '$root/${bass.toLowerCase()}',
            ],
          ],
          before: pitch,
          pitchOf: _bassPitch,
        ),
    ];

/// Every root with every quality, over its own bass.
List<String> _slashChords() => [
      for (final root in _pitches.keys)
        for (final quality in _qualities) '$root$quality/$root',
    ];

void main() {
  group('Chord.transpose', () {
    test('moves every root to the right pitch and keeps the rest', () {
      expect(_wrongRoots(), isEmpty);
    });

    test('moves every bass to the right pitch', () {
      expect(_wrongBasses(), isEmpty);
    });

    test('moves every root and bass to the right pitch in every key', () {
      expect(_wrongRootsInKeys(), isEmpty);
      expect(_wrongBassesInKeys(), isEmpty);
    });

    test('returns to the pitch that it came from', () {
      expect(_lostOnTheWayBack(null), isEmpty);
      expect(_lostOnTheWayBack('C'), isEmpty);
      expect(_lostOnTheWayBack('Ebm'), isEmpty);
    });

    test('gives a name that reads back as the same chord', () {
      expect(_changedByReading(_slashChords()), isEmpty);
    });
  });
}
