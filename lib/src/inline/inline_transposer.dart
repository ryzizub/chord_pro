import 'package:chord_pro/src/chord/chord.dart';
import 'package:chord_pro/src/chord/chord_text.dart';
import 'package:chord_pro/src/inline/inline_token.dart';
import 'package:chord_pro/src/util/equality.dart';

/// [token] with [move] applied to its chords. Any token without a chord, and
/// one whose chords stay, comes back as it is.
InlineToken moveChordsOf(InlineToken token, Chord Function(Chord) move) {
  if (token is! ChordToken) return token;
  final chords = List<Chord>.unmodifiable(token.chords.map(move));
  if (listEquals(chords, token.chords)) return token;
  return ChordToken(
    raw: replaceChords(token.raw, token.chords, chords),
    chord: token.chord == null ? null : chords.single,
    chords: chords,
    span: token.span,
  );
}
