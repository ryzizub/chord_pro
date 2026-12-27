import 'package:chord_pro/src/chord/note_name.dart';

/// Transposes the name of a [key] by [semitones].
///
/// See [KeyName.rename] for the name that it gets. Returns [key] as it is when
/// it does not move or cannot be read.
///
/// Spec: <https://www.chordpro.org/chordpro/keys_and_transpositions/>
String transposeKeyName(
  String key,
  int semitones, {
  AccidentalPreference? accidentals,
  bool forceCommonKeys = false,
}) {
  final names = key.split('/').map(KeyName.tryParse).toList(growable: false);
  if (names.contains(null)) return key;
  final renamed = [
    for (final name in names)
      name!.rename(
        semitones,
        accidentals: accidentals,
        forceCommonKeys: forceCommonKeys,
      ),
  ];
  return identical(renamed.first, names.first) ? key : renamed.join('/');
}

/// Whether [key] names a key in the way that ChordPro asks for, with its note
/// in upper case.
bool isKeyName(String key) => key.split('/').every((name) {
      final read = KeyName.tryParse(name);
      return read != null && !read.isLowerCase;
    });

/// The name of a key: `G`, `F#m`, `Es-Dur` or `D dorian`.
class KeyName {
  const KeyName._(
    this.tonic,
    this._mode,
    this._suffix, {
    required this.isLowerCase,
  });

  /// Reads the name of a key, or returns `null` when [text] is none.
  ///
  /// Brackets as in `{key: [C]}` are left out (Song.pm:2259). A name in lower
  /// case is a minor key unless it says otherwise: `a`, but `es-Dur`.
  static KeyName? tryParse(String text) {
    final name = text.replaceAll(_brackets, '').trim();
    final tonic = NoteName.readFrom(name, allowLowerCase: true);
    if (tonic == null) return null;
    final suffix = name.substring(tonic.length);
    final word = _firstWord.matchAsPrefix(suffix)!;
    if (_letter.hasMatch(suffix.substring(word.end))) return null;
    final isLowerCase = name[0] != name[0].toUpperCase();
    final mode = suffix == '-' || isLowerCase && word[1]!.isEmpty
        ? _Mode.aeolian
        : _modeNames[word[1]] ?? _modeNames[word[1]!.toLowerCase()];
    if (mode == null) return null;
    return KeyName._(tonic, mode, suffix, isLowerCase: isLowerCase);
  }

  /// The note that the key is named after.
  final NoteName tonic;

  /// Whether the name is written in lower case, which ChordPro does not read.
  final bool isLowerCase;

  final _Mode _mode;
  final String _suffix;

  /// The key [semitones] higher, or this one when it does not move.
  ///
  /// The new key is the one that musicians write: of two names for the same
  /// key the one with fewer accidentals, and `F#` and `D#m` where both have
  /// six (`keys.flats` is off by default).
  ///
  /// With [accidentals] it is written in sharps or in flats instead. With
  /// [forceCommonKeys] a name with more than six accidentals gives way to the
  /// common one, also when the key does not move.
  KeyName rename(
    int semitones, {
    AccidentalPreference? accidentals,
    bool forceCommonKeys = false,
  }) {
    final pitch = tonic.semitone + semitones;
    // Each mode shares its scale with a major key, so the usual name of that
    // key gives the name of this one.
    final major = _majorKeys[(pitch - _mode.semitone) % 12];
    final letter = (NoteName.readFrom(major)!.letter + _mode.degree) % 7;
    final common = _on(NoteName.onLetter(letter, pitch));
    final wanted = accidentals != null
        ? _on(NoteName.fromSemitone(pitch, accidentals))
        : semitones % 12 == 0
            ? this
            : common;
    final isUncommon = wanted._accidentalCount > common._accidentalCount;
    return forceCommonKeys && isUncommon ? common : wanted;
  }

  KeyName _on(NoteName tonic) =>
      KeyName._(tonic, _mode, _suffix, isLowerCase: isLowerCase);

  /// How many letters a note [interval] semitones above the tonic stands above
  /// it, or `null` when it is neither in the scale nor one of the notes that
  /// have the same letter in every mode, such as the raised seventh of minor.
  int? stepAt(int interval) {
    final semitones = interval % 12;
    final step = _majorScale.indexOf(semitones);
    if (step >= 0) return step;
    final degree = _majorScale.indexOf((semitones + _mode.semitone) % 12);
    return degree < 0 ? null : (degree - _mode.degree) % 7;
  }

  /// How many sharps or flats the key has.
  int get _accidentalCount {
    final major = NoteName.onLetter(
      (tonic.letter - _mode.degree) % 7,
      tonic.semitone - _mode.semitone,
    );
    // Each fifth above C adds a sharp and each one below it a flat.
    return ('FCGDAEB'.indexOf(major.name[0]) - 1 + 7 * major.alteration).abs();
  }

  @override
  String toString() {
    final name = isLowerCase ? tonic.name.toLowerCase() : tonic.name;
    return '$name$_suffix';
  }
}

/// Semitones above the tonic of each note of a major scale.
const List<int> _majorScale = [0, 2, 4, 5, 7, 9, 11];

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
