import 'package:chord_pro/src/chord/key_name.dart';
import 'package:chord_pro/src/chord/note_name.dart';

/// Names the notes of a transposition.
///
/// With a key, a note of its scale gets the name that it has in the scale of
/// the new key. Any other note keeps the sharp or the flat that the source
/// chose, so that `Eb` in C is `F` in D and `Bb` in G, never `A#` (ADR 0010).
///
/// Without a key the names are sharp on the way up and flat on the way down
/// (`directives-transpose/`).
class Spelling {
  /// The names for a move by [semitones] from [key].
  ///
  /// With [accidentals] every name is sharp or flat after it, unless
  /// [forceCommonKeys] is set and the new key then has a more common name.
  factory Spelling(
    int semitones, {
    String? key,
    AccidentalPreference? accidentals,
    bool forceCommonKeys = false,
  }) {
    // `C/Am` names two keys with the same notes.
    final from = key == null ? null : KeyName.tryParse(key.split('/').first);
    if (from == null) return Spelling._(semitones, accidentals);
    final to = from.rename(
      semitones,
      accidentals: accidentals,
      forceCommonKeys: forceCommonKeys,
    );
    final isLiteral = accidentals != null &&
        to.tonic.name ==
            NoteName.fromSemitone(to.tonic.semitone, accidentals).name;
    return Spelling._(semitones, isLiteral ? accidentals : null, from, to);
  }

  const Spelling._(this._semitones, this._accidentals, [this._from, this._to]);

  final int _semitones;

  /// How to write every note, or `null` to go by the key or the direction.
  final AccidentalPreference? _accidentals;

  final KeyName? _from;
  final KeyName? _to;

  /// Whether every note keeps the name it has.
  bool get isUnchanged =>
      _accidentals == null && _semitones % 12 == 0 && identical(_from, _to);

  /// The new name of [note], the root of a chord.
  ///
  /// `E#` and `B#` are only given to a chord that [isDiminished]: its root
  /// leads to the next note of the scale, as `E#dim` leads to `F#`.
  NoteName root(NoteName note, {bool isDiminished = false}) {
    final name = _inKey(note, isDiminished: isDiminished);
    if (isDiminished || name.alteration <= 0) return name;
    final simple = NoteName.fromSemitone(
      name.semitone,
      AccidentalPreference.sharps,
    );
    return simple.alteration == 0 ? simple : name;
  }

  /// The new name of [note], a bass without a chord above it.
  NoteName loneBass(NoteName note) => _inKey(note);

  /// The new name of [note], the bass of a chord whose root was [root] and is
  /// now [newRoot].
  ///
  /// It stands as many letters above the root as a chord is built, so that a
  /// third stays a third: `Ab/C` is `A/C#` and not `A/Db`.
  NoteName bass(
    NoteName note, {
    required NoteName root,
    required NoteName newRoot,
    bool isAugmented = false,
  }) {
    final pitch = note.semitone + _semitones;
    final accidentals = _accidentals;
    if (accidentals != null) return NoteName.fromSemitone(pitch, accidentals);
    final letters = switch ((note.semitone - root.semitone) % 12) {
      2 => 1,
      3 || 4 => 2,
      5 => 3,
      7 => 4,
      8 => isAugmented ? 4 : 5,
      9 => 5,
      10 || 11 => 6,
      // The root itself, or a step that the source has to name: `C/F#`.
      _ => note.letter - root.letter,
    };
    return _plain(NoteName.onLetter((newRoot.letter + letters) % 7, pitch));
  }

  NoteName _inKey(NoteName note, {bool isDiminished = false}) {
    final pitch = note.semitone + _semitones;
    final from = _from;
    final to = _to;
    if (_accidentals != null || from == null || to == null) {
      return NoteName.fromSemitone(pitch, _accidentals ?? _byDirection);
    }
    final step = _stepOf(note, from, isDiminished: isDiminished);
    return _plain(NoteName.onLetter((to.tonic.letter + step) % 7, pitch));
  }

  AccidentalPreference get _byDirection =>
      _semitones < 0 ? AccidentalPreference.flats : AccidentalPreference.sharps;
}

/// How many letters [note] stands above the tonic of [key].
int _stepOf(NoteName note, KeyName key, {required bool isDiminished}) {
  final interval = (note.semitone - key.tonic.semitone) % 12;
  final step = key.stepAt(interval);
  if (step != null) return step;
  // Between two notes of the scale: the lower one raised or the upper one
  // lowered.
  final raised = key.stepAt(interval - 1)!;
  final lowered = key.stepAt(interval + 1)!;
  // The raised fourth leads to the dominant, as any diminished chord leads
  // up. The other notes are borrowed from the minor key.
  final usual = interval == 6 || isDiminished ? raised : lowered;
  final written = (note.letter - key.tonic.letter) % 7;
  if (written != raised && written != lowered) return usual;
  final other = NoteName.onLetter(
    (key.tonic.letter + raised + lowered - written) % 7,
    note.semitone,
  );
  // With a double accidental as the only other name the source had no choice:
  // the lowered sixth of D flat is always written `A`.
  if (other.alteration.abs() == 2) return usual;
  if (note.alteration != 0) return written;
  // `B`, `E`, `C` and `F` are also written where `Cb`, `Fb`, `B#` and `E#` are
  // meant: `B` in A flat is the lowered third, `Cdim` in F sharp the raised
  // fourth.
  if (written == raised) return usual;
  return interval == 6 && isDiminished ? raised : lowered;
}

/// [name], or the plain name of its pitch when it has a double accidental.
NoteName _plain(NoteName name) => name.alteration.abs() < 2
    ? name
    : NoteName.fromSemitone(
        name.semitone,
        name.alteration > 0
            ? AccidentalPreference.sharps
            : AccidentalPreference.flats,
      );
