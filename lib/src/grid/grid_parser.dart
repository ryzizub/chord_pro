import 'package:chord_pro/src/chord/chord.dart';
import 'package:chord_pro/src/chord/chord_text.dart';
import 'package:chord_pro/src/grid/grid_line.dart';
import 'package:chord_pro/src/inline/inline_token.dart';
import 'package:chord_pro/src/inline/inline_tokenizer.dart';
import 'package:chord_pro/src/source/raw_line.dart';
import 'package:chord_pro/src/source/source_span.dart';

/// Splits one [line] of a grid into its margins, bar lines and cells.
///
/// Recognises:
///  - `|`, `||`, `|.`, `|:`, `:|`, `:|:` and the voltas `|1`, `:|2`,
///    `:|2>` → [GridBar]
///  - `%` and `%%` → [GridRepeat]
///  - everything else → [GridCell], whose parts a `~` separates: `.`, `/`,
///    a chord, and in a strum line an arrow such as `dn` or `ua+`
///
/// The tokens are separated by spaces, so `|C` is no bar line but a cell with a
/// chord. A line without a bar line is all [GridLine.leftMargin], and a
/// blank line gives an empty [GridLine].
///
/// When [notesMode] is `true`, lowercase `a`–`g` are chords, also `d` in a
/// strum line, where `dn` stays the arrow (mirrors the `settings.notes`
/// config).
///
/// Spec: <https://www.chordpro.org/chordpro/directives-env_grid/>
GridLine parseGridLine(RawLine line, {bool notesMode = false}) =>
    _GridParser(line, notesMode: notesMode).parse();

class _GridParser {
  _GridParser(this.line, {required this.notesMode});

  final RawLine line;
  final bool notesMode;
  GridStrum? strum;

  GridLine parse() {
    final text = line.text;
    if (!text.contains('|')) {
      return GridLine(leftMargin: _leftMargin(text));
    }
    final start = _firstBar(text);
    final end = _wordEnd(text, text.lastIndexOf('|'));
    final words = _word.allMatches(text.substring(0, end), start);
    final tokens = [
      for (final (index, word) in words.indexed)
        _token(word[0]!, word.start, isFirst: index == 0),
    ];
    return GridLine(
      leftMargin: _leftMargin(text.substring(0, start)),
      tokens: List.unmodifiable(tokens),
      rightMargin: _rightMargin(end),
      strum: strum,
    );
  }

  /// The tokens of [text], which starts the line, without the spaces around
  /// it.
  List<InlineToken> _leftMargin(String text) {
    final tokens = _tokenize(text.trimRight());
    if (tokens.isEmpty) return const [];
    final first = tokens.first;
    if (first is! TextToken) return tokens;
    final unindented = first.text.trimLeft();
    final indent = first.text.length - unindented.length;
    return List.unmodifiable([
      if (unindented.isNotEmpty)
        TextToken(
          text: unindented,
          span: SourceSpan(
            line: first.span.line,
            column: first.span.column + indent,
            length: first.span.length - indent,
          ),
        ),
      ...tokens.skip(1),
    ]);
  }

  /// The tokens after the last bar line, which ends at [end], without the
  /// spaces around them.
  List<InlineToken> _rightMargin(int end) {
    final text = line.text.substring(end);
    final margin = text.trim();
    if (margin.isEmpty) return const [];
    // The tokenizer counts columns from the start of its line. Blank brackets
    // in place of the grid keep them right, and are left out again.
    final start = end + text.indexOf(margin);
    final tokens = _tokenize('[${' ' * (start - 2)}]$margin');
    return List.unmodifiable(tokens.where((t) => t.span.column > start));
  }

  List<InlineToken> _tokenize(String text) => tokenizeInline(
        RawLine(number: line.number, text: text),
        notesMode: notesMode,
      );

  GridToken _token(String word, int start, {required bool isFirst}) {
    final span = SourceSpan(
      line: line.number,
      column: start + 1,
      length: word.length,
    );
    final bar = _bar(word, span) ?? (isFirst ? _strumBar(word, span) : null);
    if (bar != null) return bar;
    if (word == '%') return GridRepeat(measures: 1, span: span);
    if (word == '%%') return GridRepeat(measures: 2, span: span);
    return GridCell(
      parts: List.unmodifiable(word.split('~').map(_part)),
      span: span,
    );
  }

  /// "A grid line becomes a strum by putting `S` immediately after the first
  /// bar symbol." An `s` leaves the bar lines out.
  GridBar? _strumBar(String word, SourceSpan span) {
    final style = switch (word[word.length - 1]) {
      'S' => GridStrum.withBars,
      's' => GridStrum.withoutBars,
      _ => null,
    };
    if (style == null) return null;
    final bar = _bar(word.substring(0, word.length - 1), span);
    if (bar != null) strum = style;
    return bar;
  }

  GridCellPart _part(String text) {
    if (text.isEmpty || text == '.') return const GridEmpty();
    if (text == '/') return const GridSlash();
    final mark = strum == null ? null : _strumMark(text);
    return mark ?? _chord(text);
  }

  GridStrumMark? _strumMark(String text) {
    // "If you are using notenames then you can not use `d` if that would be
    // a valid chord."
    if (notesMode && text == 'd') return null;
    final match = _strumMarkRe.firstMatch(text);
    if (match == null) return null;
    return GridStrumMark(
      text: text,
      direction: switch (text[0]) {
        'u' => StrumDirection.up,
        'd' => StrumDirection.down,
        _ => null,
      },
      isAccented: text.endsWith('+'),
      isArpeggio: match[2] == 'a',
      isMuted: text == 'x' || match[1] == 'x',
      isStaccato: match[2] == 's',
    );
  }

  GridChord _chord(String text) {
    // `*text` is an annotation, as in `[*text]`, and brackets around a name
    // are left out (Song.pm:2938).
    if (text.length > 1 && text.startsWith('*')) {
      return GridChord(text: text.substring(1), chord: null);
    }
    final name = _bracketed.firstMatch(text)?[1] ?? text;
    final chords = [
      for (final chord in findChords(name, notesMode: notesMode))
        // The number in `|1,2` is that of a volta and no Nashville chord.
        if (chord.system == ChordSystem.letter || !name.contains('|')) chord,
    ];
    return GridChord(
      text: chords.isEmpty ? text : name,
      chord: chords.length == 1 ? chords.single : null,
      chords: List.unmodifiable(chords),
    );
  }
}

/// The index of the first bar line in [text], which has a `|`. The `:` of a
/// `:|` belongs to it when it does not end a word.
int _firstBar(String text) {
  final pipe = text.indexOf('|');
  final hasColon = pipe > 0 && text[pipe - 1] == ':';
  if (!hasColon) return pipe;
  final startsWord = pipe == 1 || text[pipe - 2].trim().isEmpty;
  return startsWord ? pipe - 1 : pipe;
}

/// The word of a grid line that starts at [index] of [text], or `null` when
/// none does.
String? gridWordAt(String text, int index) => index < 0 || index > text.length
    ? null
    : _word.matchAsPrefix(text, index)?[0];

/// The index after the word that [index] stands in.
int _wordEnd(String text, int index) {
  final space = text.indexOf(RegExp(r'\s'), index);
  return space < 0 ? text.length : space;
}

GridBar? _bar(String word, SourceSpan span) {
  final kind = _barKinds[word];
  if (kind != null) return GridBar(text: word, kind: kind, span: span);
  final match = _voltaRe.firstMatch(word);
  if (match == null) return null;
  return GridBar(
    text: word,
    kind: _barKinds[match[1]]!,
    volta: int.parse(match[2]!),
    alignsVolta: match[3] == '>',
    span: span,
  );
}

const Map<String, GridBarKind> _barKinds = {
  '|': GridBarKind.single,
  '||': GridBarKind.doubled,
  '|.': GridBarKind.end,
  '|:': GridBarKind.repeatStart,
  ':|': GridBarKind.repeatEnd,
  ':|:': GridBarKind.repeatEndStart,
  // Not on the page, but the reference implementation reads them
  // (Song.pm:1319).
  '{': GridBarKind.repeatStart,
  '}': GridBarKind.repeatEnd,
  '}{': GridBarKind.repeatEndStart,
};

/// The digits are limited, so that the number fits an [int].
final RegExp _voltaRe = RegExp(r'^(:?\|)(\d{1,9})(>?)$');

/// A `<span …>` has spaces inside but is one word (Song.pm:1284).
final RegExp _word = RegExp(r'(?:<span\b.*?</span>|\S)+');

final RegExp _strumMarkRe = RegExp(r'^(?:x|(?:up|dn|[ud](x)?([as])?)\+?)$');

final RegExp _bracketed = RegExp(r'^\[(.+)\]$');
