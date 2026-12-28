import 'package:chord_pro/src/chord/chord.dart';
import 'package:chord_pro/src/chord/chord_text.dart';
import 'package:chord_pro/src/grid/grid_line.dart';
import 'package:chord_pro/src/grid/grid_parser.dart';
import 'package:chord_pro/src/inline/inline_token.dart';
import 'package:chord_pro/src/inline/inline_transposer.dart';

/// Applies [move] to every chord of [grid], in its cells and its margins, and
/// writes the new names into [text], which is the same line as text.
///
/// Only the names change: the spaces between the cells stay, so the bar lines
/// of two lines may no longer stand under each other. A [text] that does not
/// belong to [grid] stays as it is.
({GridLine grid, String text}) moveGridLine(
  GridLine grid,
  String text,
  Chord Function(Chord) move,
) =>
    _GridMover(text, move).moveLine(grid);

/// Moves the tokens of a line from left to right, and writes its new text.
class _GridMover {
  _GridMover(this.text, this.move);

  final String text;
  final Chord Function(Chord) move;

  final _out = StringBuffer();

  /// Up to where [text] is written to [_out].
  int _written = 0;

  /// How much further right the next token stands in [text] than in the
  /// source, where its span is. The names of a line that was moved before may
  /// have another length than in the source.
  int _shift = 0;

  /// Whether each token so far was found in [text].
  bool _isTextOfGrid = true;

  ({GridLine grid, String text}) moveLine(GridLine grid) {
    // The order matters: each step continues where the one before it ended.
    final leftMargin = _moveMargin(grid.leftMargin);
    final tokens = [for (final token in grid.tokens) _moveToken(token)];
    final rightMargin = _moveMargin(grid.rightMargin);
    final moved = GridLine(
      leftMargin: leftMargin,
      tokens: List.unmodifiable(tokens),
      rightMargin: rightMargin,
      strum: grid.strum,
    );
    if (!_isTextOfGrid) return (grid: moved, text: text);
    _out.write(text.substring(_written));
    return (grid: moved, text: _out.toString());
  }

  List<InlineToken> _moveMargin(List<InlineToken> margin) =>
      List.unmodifiable([for (final token in margin) _moveInline(token)]);

  InlineToken _moveInline(InlineToken token) {
    final moved = moveChordsOf(token, move);
    if (token is ChordToken && moved is ChordToken) {
      // The column of a span counts from 1, so it is the index of the name
      // after the bracket.
      _replace(token.span.column + _shift, token.raw, moved.raw);
      _shift += token.raw.length + '[]'.length - token.span.length;
    }
    return moved;
  }

  GridToken _moveToken(GridToken token) {
    if (token is! GridCell) return token;
    final start = token.span.column - 1 + _shift;
    final word = gridWordAt(text, start) ?? '';
    final parts = List<GridCellPart>.unmodifiable(token.parts.map(_movePart));
    _replace(start, word, _wordWith(parts, token.parts, word));
    _shift += word.length - token.span.length;
    return GridCell(parts: parts, span: token.span);
  }

  /// [word], the text of a cell with the parts [from], with the parts [to].
  String _wordWith(
    List<GridCellPart> to,
    List<GridCellPart> from,
    String word,
  ) {
    final written = word.split('~');
    if (written.length != from.length) {
      _isTextOfGrid = false;
      return word;
    }
    return [
      for (final (index, text) in written.indexed)
        switch ((from[index], to[index])) {
          // The text of a chord is without the brackets that may stand here.
          (GridChord(text: final before), GridChord(text: final after)) =>
            text.replaceFirst(before, after),
          _ => text,
        },
    ].join('~');
  }

  GridCellPart _movePart(GridCellPart part) {
    if (part is! GridChord || part.chords.isEmpty) return part;
    final chords = List<Chord>.unmodifiable(part.chords.map(move));
    return GridChord(
      text: replaceChords(part.text, part.chords, chords),
      chord: part.chord == null ? null : chords.single,
      chords: chords,
    );
  }

  /// Writes [next] in place of [old], which stands at [start] of [text].
  void _replace(int start, String old, String next) {
    _isTextOfGrid = _isTextOfGrid &&
        old.isNotEmpty &&
        start >= _written &&
        start <= text.length &&
        text.startsWith(old, start);
    if (!_isTextOfGrid) return;
    _out
      ..write(text.substring(_written, start))
      ..write(next);
    _written = start + old.length;
  }
}
