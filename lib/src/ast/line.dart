import 'package:chord_pro/src/ast/section.dart';
import 'package:chord_pro/src/chord/chord_definition.dart';
import 'package:chord_pro/src/directive/image_directive.dart';
import 'package:chord_pro/src/grid/grid_line.dart';
import 'package:chord_pro/src/inline/inline_token.dart';
import 'package:chord_pro/src/source/source_span.dart';
import 'package:chord_pro/src/util/equality.dart';

/// What flavour of content a [Line] carries.
enum LineKind {
  /// Lyrics + chords broken into [InlineToken]s.
  structured,

  /// Raw text from a verbatim block (tab/grid/abc/ly/svg/textblock).
  verbatim,

  /// A typeset comment emitted by `{comment}` and friends.
  comment,

  /// An embedded image emitted by `{image: …}`.
  image,

  /// A layout break emitted by `{new_page}` / `{column_break}` etc.
  layoutBreak,

  /// A column-count change emitted by `{columns: N}` / `{col: N}`.
  columns,

  /// Chord diagrams emitted by `{chord: …}`.
  chordDiagrams,
}

/// Which kind of layout break a [Line] requests.
enum LayoutBreak {
  /// `{new_page}` / `{np}`.
  newPage,

  /// `{new_physical_page}` / `{npp}`.
  newPhysicalPage,

  /// `{column_break}` / `{colb}`.
  columnBreak,
}

/// Visual style requested by a comment-family directive.
enum CommentStyle {
  /// `{comment}` / `{c}`.
  plain,

  /// `{comment_italic}` / `{ci}`.
  italic,

  /// `{comment_box}` / `{cb}`.
  box,

  /// `{highlight}`.
  highlight,
}

/// A single rendered line within a [Section].
///
/// Structured lines carry parsed [tokens]; verbatim lines carry raw
/// [verbatim] text, and in a grid also [grid]; comment lines carry a
/// [comment] string, its [tokens] and a [commentStyle]; image lines carry an
/// [image] payload; layout-break and column lines carry a [layoutBreak] and a
/// [columns] count; lines of chord diagrams carry [chordDiagrams].
class Line {
  /// Creates a structured line whose body is a list of [InlineToken]s.
  const Line({required this.tokens, required this.span})
      : kind = LineKind.structured,
        verbatim = null,
        comment = null,
        commentStyle = null,
        image = null,
        layoutBreak = null,
        columns = null,
        chordDiagrams = const [],
        grid = null;

  /// Creates a verbatim line (used inside tab/grid/abc/ly blocks). A line of
  /// a grid also has its cells in [grid].
  const Line.verbatim({
    required String this.verbatim,
    required this.span,
    this.grid,
  })  : kind = LineKind.verbatim,
        tokens = const [],
        comment = null,
        commentStyle = null,
        image = null,
        layoutBreak = null,
        columns = null,
        chordDiagrams = const [];

  /// Creates a comment line emitted by a `{comment}`-family directive.
  const Line.comment({
    required String this.comment,
    required CommentStyle this.commentStyle,
    required this.span,
    this.tokens = const [],
  })  : kind = LineKind.comment,
        verbatim = null,
        image = null,
        layoutBreak = null,
        columns = null,
        chordDiagrams = const [],
        grid = null;

  /// Creates an image line emitted by an `{image: …}` directive.
  const Line.image({
    required ImageDirective this.image,
    required this.span,
  })  : kind = LineKind.image,
        tokens = const [],
        verbatim = null,
        comment = null,
        commentStyle = null,
        layoutBreak = null,
        columns = null,
        chordDiagrams = const [],
        grid = null;

  /// Creates a layout-break line emitted by `{new_page}` and friends.
  const Line.layoutBreak({
    required LayoutBreak this.layoutBreak,
    required this.span,
  })  : kind = LineKind.layoutBreak,
        tokens = const [],
        verbatim = null,
        comment = null,
        commentStyle = null,
        image = null,
        columns = null,
        chordDiagrams = const [],
        grid = null;

  /// Creates a column-count line emitted by a `{columns: N}` directive.
  const Line.columns({required int this.columns, required this.span})
      : kind = LineKind.columns,
        tokens = const [],
        verbatim = null,
        comment = null,
        commentStyle = null,
        image = null,
        layoutBreak = null,
        chordDiagrams = const [],
        grid = null;

  /// Creates a line of chord diagrams emitted by `{chord: …}` directives.
  const Line.chordDiagrams({required this.chordDiagrams, required this.span})
      : kind = LineKind.chordDiagrams,
        tokens = const [],
        verbatim = null,
        comment = null,
        commentStyle = null,
        image = null,
        layoutBreak = null,
        columns = null,
        grid = null;

  /// Discriminator across line flavours.
  final LineKind kind;

  /// Parsed tokens of a structured line, or of the text of a comment line.
  /// Empty for the other kinds.
  final List<InlineToken> tokens;

  /// Raw text for a verbatim line, or `null` if not verbatim.
  final String? verbatim;

  /// The bar lines, cells and margins of a line in a `{start_of_grid}`
  /// body, or `null` for every other line. [verbatim] has the same line as
  /// written.
  final GridLine? grid;

  /// Comment text (without the directive name), or `null` if not a comment.
  ///
  /// This is the whole text as written, `Intro [C]`. [tokens] has its parts.
  final String? comment;

  /// Comment style, or `null` if not a comment.
  final CommentStyle? commentStyle;

  /// Embedded image directive, or `null` if not an image line.
  final ImageDirective? image;

  /// Layout break kind, or `null` if not a layout-break line.
  final LayoutBreak? layoutBreak;

  /// Number of columns the song is laid out in from this line onward, or
  /// `null` if not a column line.
  ///
  /// A song may change it any number of times (ChordPro 6.110).
  /// Spec: <https://www.chordpro.org/chordpro/directives-columns/>
  final int? columns;

  /// The chords whose diagrams stand on this line, or an empty list if it
  /// is not a line of chord diagrams.
  ///
  /// `{chord}` directives that follow each other share one line. An entry
  /// with a name only shows a known chord. The entries define nothing: the
  /// chords that `{define}` declares are in `Song.chordDefinitions`.
  /// Spec: <https://www.chordpro.org/chordpro/directives-chord/>
  final List<ChordDefinition> chordDiagrams;

  /// Source span covering the original line.
  final SourceSpan span;

  /// Whether this line was captured verbatim.
  bool get isVerbatim => kind == LineKind.verbatim;

  /// Whether this line is a comment-style annotation.
  bool get isComment => kind == LineKind.comment;

  /// Whether this line is an embedded image.
  bool get isImage => kind == LineKind.image;

  /// Whether this line is a layout break.
  bool get isLayoutBreak => kind == LineKind.layoutBreak;

  /// Whether this line changes the number of layout columns.
  bool get isColumns => kind == LineKind.columns;

  /// Whether this line shows chord diagrams.
  bool get isChordDiagrams => kind == LineKind.chordDiagrams;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Line &&
          other.kind == kind &&
          listEquals(other.tokens, tokens) &&
          other.verbatim == verbatim &&
          other.grid == grid &&
          other.comment == comment &&
          other.commentStyle == commentStyle &&
          other.image == image &&
          other.layoutBreak == layoutBreak &&
          other.columns == columns &&
          listEquals(other.chordDiagrams, chordDiagrams) &&
          other.span == span;

  @override
  int get hashCode => Object.hash(
        kind,
        Object.hashAll(tokens),
        verbatim,
        grid,
        comment,
        commentStyle,
        image,
        layoutBreak,
        columns,
        Object.hashAll(chordDiagrams),
        span,
      );
}
