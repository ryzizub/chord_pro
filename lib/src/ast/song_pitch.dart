import 'package:chord_pro/src/ast/transpose_qualifier.dart';
import 'package:chord_pro/src/chord/key_name.dart';
import 'package:chord_pro/src/source/source_span.dart';

/// The key, the capo and the transposition in effect at a place in a song.
///
/// `{key}`, `{capo}` and `{transpose}` each apply from where they stand, so a
/// song may have several of these. `Song.pitchAt` gives the one for a line.
///
/// Spec: <https://www.chordpro.org/chordpro/keys_and_transpositions/>
class SongPitch {
  /// Creates a new [SongPitch].
  const SongPitch({
    this.span,
    this.key,
    this.capo = 0,
    this.transposition = 0,
    this.transposeQualifier = TransposeQualifier.none,
  });

  /// The directive from which on this applies, or `null` for the start of the
  /// song.
  final SourceSpan? span;

  /// The last `{key}` as written but without brackets, or `null` before the
  /// first one.
  final String? key;

  /// The fret of the capo; 0 without one.
  final int capo;

  /// The semitones of every `{transpose}` so far.
  ///
  /// Each value adds to the ones before it, and a `{transpose}` without a
  /// value takes the last one back (`directives-transpose/`).
  final int transposition;

  /// The last letter of a `{transpose}` (`s`, `f` or `k`), which stays in
  /// effect when a later one has none.
  ///
  /// It says how to write the chords. The keys have their usual names in any
  /// case.
  final TransposeQualifier transposeQualifier;

  /// The key of the chords as they are printed: [key] with the
  /// [transposition], but without the capo. `key.print` in ChordPro.
  ///
  /// `null` without a [key]. A key that cannot be read is given as written.
  String? get printedKey => _keyAfter(transposition);

  /// The key that the listener hears: [key] with the [transposition] and the
  /// [capo]. `key.sound` in ChordPro.
  ///
  /// `null` without a [key]. A key that cannot be read is given as written.
  String? get soundingKey => _keyAfter(transposition + capo);

  String? _keyAfter(int semitones) {
    final key = this.key;
    return key == null ? null : transposeKeyName(key, semitones);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SongPitch &&
          other.span == span &&
          other.key == key &&
          other.capo == capo &&
          other.transposition == transposition &&
          other.transposeQualifier == transposeQualifier;

  @override
  int get hashCode =>
      Object.hash(span, key, capo, transposition, transposeQualifier);

  @override
  String toString() => 'SongPitch(key: $key, capo: $capo, '
      'transposition: $transposition, '
      'transposeQualifier: ${transposeQualifier.name})';
}
