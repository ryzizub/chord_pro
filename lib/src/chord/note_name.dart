/// How to spell a chromatic root note when transposing.
enum AccidentalPreference {
  /// Spell with sharps (`C#`, `D#`, `F#`, `G#`, `A#`).
  sharps,

  /// Spell with flats (`Db`, `Eb`, `Gb`, `Ab`, `Bb`).
  flats,
}

/// A note name found at the start of a text: `C`, `F#`, `Bes`, `Ebb`.
///
/// Besides the names of the common notation (`notes/common.json` of the
/// reference implementation) this reads the white keys that are written with
/// an accidental (`Cb`, `E#`), double accidentals (`F##`) and the German `H`.
class NoteName {
  const NoteName._(this.letter, this.alteration, this.length);

  /// The name of the pitch [semitone] that is written on [letter].
  factory NoteName.onLetter(int letter, int semitone) {
    // From -6 to 5, so that B sharp is one up from B and not eleven down.
    final alteration = (semitone - _naturals[letter] + 6) % 12 - 6;
    return NoteName._(letter, alteration, 1 + alteration.abs());
  }

  /// The name of the pitch [semitone]: a plain letter, or else one with a
  /// sharp or a flat after [accidentals].
  factory NoteName.fromSemitone(
    int semitone,
    AccidentalPreference accidentals,
  ) {
    final pitch = semitone % 12;
    final natural = _naturals.indexOf(pitch);
    if (natural >= 0) return NoteName._(natural, 0, 1);
    return accidentals == AccidentalPreference.sharps
        ? NoteName._(_naturals.indexOf(pitch - 1), 1, 2)
        : NoteName._(_naturals.indexOf(pitch + 1), -1, 2);
  }

  /// Reads the note name at the start of [text], or returns `null` when there
  /// is none.
  ///
  /// With [allowLowerCase] the letter may also be in lower case.
  static NoteName? readFrom(String text, {bool allowLowerCase = false}) {
    if (text.isEmpty) return null;
    final first = allowLowerCase ? text[0].toUpperCase() : text[0];
    final letter = _letters.indexOf(first == 'H' ? 'B' : first);
    if (letter < 0) return null;

    final sign = _signAt(text, 1);
    if (sign != 0) {
      // `Bbb5` is B flat with a flat fifth, `Bbb` is B double flat.
      final isDouble = _signAt(text, 2) == sign &&
          _alteredDegree.matchAsPrefix(text, 3) == null;
      return isDouble
          ? NoteName._(letter, 2 * sign, 3)
          : NoteName._(letter, sign, 2);
    }
    // `Bis` asks for a repeat and `His` is a word, so neither is a note.
    if (text.startsWith('is', 1) && 'CDEFGA'.contains(first)) {
      return NoteName._(letter, 1, 3);
    }
    if (text.startsWith('es', 1) && first != 'H') {
      return NoteName._(letter, -1, 3);
    }
    // `Asus` is A with a suspension, not A flat.
    if (text.startsWith('s', 1) &&
        !text.startsWith('us', 2) &&
        'AE'.contains(first)) {
      return NoteName._(letter, -1, 2);
    }
    return NoteName._(letter, 0, 1);
  }

  /// Position of the letter in `CDEFGAB`, from 0 to 6.
  final int letter;

  /// Semitones that the accidental adds, from -2 for a double flat to 2.
  final int alteration;

  /// How many characters of the text the name takes.
  final int length;

  /// Pitch in semitones above C, from 0 to 11.
  int get semitone => (_naturals[letter] + alteration) % 12;

  /// The name with `#` and `b`, whatever it was read from.
  String get name =>
      _letters[letter] + (alteration < 0 ? 'b' : '#') * alteration.abs();
}

const String _letters = 'CDEFGAB';

/// Semitones above C of each letter in [_letters].
const List<int> _naturals = [0, 2, 4, 5, 7, 9, 11];

/// Degrees of a chord that are written with an accidental.
final RegExp _alteredDegree = RegExp('5|9|11|13');

/// What the accidental sign at [index] adds to the pitch; 0 without one.
int _signAt(String text, int index) {
  if (index >= text.length) return 0;
  return switch (text[index]) {
    '#' || '♯' => 1,
    'b' || '♭' => -1,
    _ => 0,
  };
}
