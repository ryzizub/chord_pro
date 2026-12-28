import 'package:chord_pro/src/chord/chord.dart';
import 'package:chord_pro/src/inline/inline_token.dart';
import 'package:chord_pro/src/source/source_span.dart';
import 'package:chord_pro/src/util/equality.dart';

/// One line of a `{start_of_grid}` body, split into its margins, bar lines
/// and cells.
///
/// Spec: <https://www.chordpro.org/chordpro/directives-env_grid/>
final class GridLine {
  /// Creates a new [GridLine].
  const GridLine({
    this.leftMargin = const [],
    this.tokens = const [],
    this.rightMargin = const [],
    this.strum,
  });

  /// Text and chords before the first bar line. A line without a bar line is
  /// all left margin. Empty when nothing stands there.
  final List<InlineToken> leftMargin;

  /// Bar lines, cells and repeats in source order, from the first bar line
  /// to the last one. Empty when the line has no bar line.
  final List<GridToken> tokens;

  /// Text and chords after the last bar line, such as `repeat 4 times`.
  /// Empty when nothing stands there.
  final List<InlineToken> rightMargin;

  /// How to draw the bar lines when this is a strum line, or `null` when it
  /// is a line of chords.
  final GridStrum? strum;

  /// Whether nothing stands on the line.
  bool get isEmpty =>
      leftMargin.isEmpty && tokens.isEmpty && rightMargin.isEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridLine &&
          listEquals(other.leftMargin, leftMargin) &&
          listEquals(other.tokens, tokens) &&
          listEquals(other.rightMargin, rightMargin) &&
          other.strum == strum;

  @override
  int get hashCode => Object.hash(
        Object.hashAll(leftMargin),
        Object.hashAll(tokens),
        Object.hashAll(rightMargin),
        strum,
      );

  @override
  String toString() => 'GridLine(${tokens.join(' ')})';
}

/// How a strum line is drawn.
enum GridStrum {
  /// `|S`: with bar lines and cell lines.
  withBars,

  /// `|s`: without them.
  withoutBars,
}

/// Something that stands between the margins of a [GridLine].
sealed class GridToken {
  const GridToken({required this.span});

  /// Where in the source this token lives.
  final SourceSpan span;
}

/// The symbol of a [GridBar].
enum GridBarKind {
  /// `|`
  single,

  /// `||`
  doubled,

  /// `|.`: the end of the song or of a part.
  end,

  /// `|:`: the start of a repeat.
  repeatStart,

  /// `:|`: the end of a repeat.
  repeatEnd,

  /// `:|:`: the end of one repeat and the start of the next.
  repeatEndStart,
}

/// A bar line.
final class GridBar extends GridToken {
  /// Creates a new [GridBar].
  const GridBar({
    required this.text,
    required this.kind,
    required super.span,
    this.volta,
    this.alignsVolta = false,
  });

  /// The symbol as written, without the `S` or `s` of a strum line.
  final String text;

  /// Which bar line it is. A volta `|1` is [GridBarKind.single] and `:|2`
  /// is [GridBarKind.repeatEnd].
  final GridBarKind kind;

  /// The number of the volta (first ending, second ending) that starts here,
  /// or `null`.
  final int? volta;

  /// Whether the volta stands under the first volta of the previous line,
  /// as `:|2>` asks for.
  final bool alignsVolta;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridBar &&
          other.text == text &&
          other.kind == kind &&
          other.volta == volta &&
          other.alignsVolta == alignsVolta &&
          other.span == span;

  @override
  int get hashCode => Object.hash(text, kind, volta, alignsVolta, span);

  @override
  String toString() => 'GridBar($text)';
}

/// A measure or two that sound like the ones before: `%` and `%%`.
///
/// It takes one cell; the rest of the measure is empty cells.
final class GridRepeat extends GridToken {
  /// Creates a new [GridRepeat].
  const GridRepeat({required this.measures, required super.span});

  /// The number of measures to play again: 1 for `%` and 2 for `%%`.
  final int measures;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridRepeat && other.measures == measures && other.span == span;

  @override
  int get hashCode => Object.hash(measures, span);

  @override
  String toString() => 'GridRepeat($measures)';
}

/// A cell, which is one beat.
final class GridCell extends GridToken {
  /// Creates a new [GridCell].
  const GridCell({required this.parts, required super.span});

  /// What stands in the cell: one part, or several that share the beat when
  /// a `~` separates them (`C~G`). Never empty.
  final List<GridCellPart> parts;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridCell && listEquals(other.parts, parts) && other.span == span;

  @override
  int get hashCode => Object.hash(Object.hashAll(parts), span);

  @override
  String toString() => 'GridCell(${parts.join('~')})';
}

/// One part of a [GridCell].
sealed class GridCellPart {
  const GridCellPart();
}

/// A chord, or a name that is no chord.
final class GridChord extends GridCellPart {
  /// Creates a new [GridChord].
  const GridChord({
    required this.text,
    required this.chord,
    List<Chord>? chords,
  }) : _chords = chords;

  /// The text to show: the name of the chord, or what stands there instead.
  /// An annotation `*Solo` is `Solo`. A chord may have parentheses or markup
  /// around it: `(C)`, `<b>C</b>`.
  final String text;

  /// The chord in [text], or `null` when there is none or more than one.
  final Chord? chord;

  final List<Chord>? _chords;

  /// Every chord in [text], in the same order: two for `C,G`. Unmodifiable.
  List<Chord> get chords =>
      _chords ?? List.unmodifiable([if (chord != null) chord!]);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridChord &&
          other.text == text &&
          other.chord == chord &&
          listEquals(other.chords, chords);

  @override
  int get hashCode => Object.hash(text, chord, Object.hashAll(chords));

  @override
  String toString() => text;
}

/// Nothing: a `.`, or no text on one side of a `~`.
final class GridEmpty extends GridCellPart {
  /// Creates a new [GridEmpty].
  const GridEmpty();

  @override
  bool operator ==(Object other) => other is GridEmpty;

  @override
  int get hashCode => (GridEmpty).hashCode;

  @override
  String toString() => '.';
}

/// A `/`: the chord is played again here.
final class GridSlash extends GridCellPart {
  /// Creates a new [GridSlash].
  const GridSlash();

  @override
  bool operator ==(Object other) => other is GridSlash;

  @override
  int get hashCode => (GridSlash).hashCode;

  @override
  String toString() => '/';
}

/// The direction of a [GridStrumMark].
enum StrumDirection {
  /// `up`, `u`
  up,

  /// `dn`, `d`
  down,
}

/// An arrow of a strum line, such as `dn` or `ua+`.
final class GridStrumMark extends GridCellPart {
  /// Creates a new [GridStrumMark].
  const GridStrumMark({
    required this.text,
    required this.direction,
    this.isAccented = false,
    this.isArpeggio = false,
    this.isMuted = false,
    this.isStaccato = false,
  });

  /// The mark as written.
  final String text;

  /// The direction of the hand, or `null` for an `x`, where nothing is
  /// strummed.
  final StrumDirection? direction;

  /// Whether the mark has a `+`.
  final bool isAccented;

  /// Whether the mark has an `a`.
  final bool isArpeggio;

  /// Whether the mark has an `x`, or is one.
  final bool isMuted;

  /// Whether the mark has an `s`.
  final bool isStaccato;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridStrumMark &&
          other.text == text &&
          other.direction == direction &&
          other.isAccented == isAccented &&
          other.isArpeggio == isArpeggio &&
          other.isMuted == isMuted &&
          other.isStaccato == isStaccato;

  @override
  int get hashCode => Object.hash(
        text,
        direction,
        isAccented,
        isArpeggio,
        isMuted,
        isStaccato,
      );

  @override
  String toString() => text;
}
