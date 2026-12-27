import 'package:chord_pro/src/chord/note_name.dart';

/// Transposes the name of a [key] by [semitones].
///
/// The new key is the one that musicians write: of two names for the same
/// key the one with fewer accidentals, and `F#` and `D#m` where both have six
/// (`keys.flats` is off by default).
///
/// Returns [key] as it is when it does not move or cannot be read.
///
/// Spec: <https://www.chordpro.org/chordpro/keys_and_transpositions/>
String transposeKeyName(String key, int semitones) {
  if (semitones % 12 == 0) return key;
  final names = key.split('/').map(KeyName.tryParse).toList(growable: false);
  if (names.contains(null)) return key;
  return names.map((name) => name!.transpose(semitones)).join('/');
}

/// The name of a key: `G`, `F#m`, `Es-Dur` or `D dorian`.
class KeyName {
  const KeyName._(this.tonic, this._mode, this._suffix);

  /// Reads the name of a key, or returns `null` when [text] is none.
  ///
  /// Brackets as in `{key: [C]}` are left out (Song.pm:2259).
  static KeyName? tryParse(String text) {
    final name = text.replaceAll(_brackets, '').trim();
    final tonic = NoteName.readFrom(name);
    if (tonic == null) return null;
    final suffix = name.substring(tonic.length);
    final word = _firstWord.matchAsPrefix(suffix)!;
    if (_letter.hasMatch(suffix.substring(word.end))) return null;
    final mode = suffix == '-'
        ? _Mode.aeolian
        : _modeNames[word[1]] ?? _modeNames[word[1]!.toLowerCase()];
    return mode == null ? null : KeyName._(tonic, mode, suffix);
  }

  /// The note that the key is named after.
  final NoteName tonic;

  final _Mode _mode;
  final String _suffix;

  /// The key [semitones] higher.
  KeyName transpose(int semitones) {
    final pitch = tonic.semitone + semitones;
    // Each mode shares its scale with a major key, so the usual name of that
    // key gives the name of this one.
    final major = _majorKeys[(pitch - _mode.semitone) % 12];
    final letter = (NoteName.readFrom(major)!.letter + _mode.degree) % 7;
    return KeyName._(NoteName.onLetter(letter, pitch), _mode, _suffix);
  }

  @override
  String toString() => '${tonic.name}$_suffix';
}

/// The major keys with at most five accidentals, and `F#`.
const List<String> _majorKeys = [
  'C', 'Db', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A', 'Bb', 'B', //
];

/// A mode, by where its tonic stands in the major scale of the same notes.
enum _Mode {
  ionian(0, 0),
  dorian(1, 2),
  phrygian(2, 4),
  lydian(3, 5),
  mixolydian(4, 7),
  aeolian(5, 9),
  locrian(6, 11);

  const _Mode(this.degree, this.semitone);

  final int degree;
  final int semitone;
}

const Map<String, _Mode> _modeNames = {
  '': _Mode.ionian,
  'M': _Mode.ionian,
  'maj': _Mode.ionian,
  'major': _Mode.ionian,
  'dur': _Mode.ionian,
  'ion': _Mode.ionian,
  'ionian': _Mode.ionian,
  'dor': _Mode.dorian,
  'dorian': _Mode.dorian,
  'phr': _Mode.phrygian,
  'phrygian': _Mode.phrygian,
  'lyd': _Mode.lydian,
  'lydian': _Mode.lydian,
  'mix': _Mode.mixolydian,
  'mixolydian': _Mode.mixolydian,
  'm': _Mode.aeolian,
  'mi': _Mode.aeolian,
  'min': _Mode.aeolian,
  'minor': _Mode.aeolian,
  'moll': _Mode.aeolian,
  'aeo': _Mode.aeolian,
  'aeolian': _Mode.aeolian,
  'loc': _Mode.locrian,
  'locrian': _Mode.locrian,
};

final RegExp _brackets = RegExp(r'[\[\]]');

final RegExp _letter = RegExp(r'\p{L}', unicode: true);

/// The word after the tonic, if there is one: `m`, ` minor`, `-Dur`.
final RegExp _firstWord = RegExp(r'[\s-]*(\p{L}*)', unicode: true);
