import 'package:chord_pro/src/source/source_span.dart';
import 'package:chord_pro/src/util/equality.dart';

/// A parsed `{define}` or `{chord}` body.
///
/// The ChordPro spec for `{define}` is:
/// `Name [base-fret N] [frets P+] [fingers P+] [keys N+]
///       [copy NAME] [copyall NAME] [display NAME]
///       [format "FORMAT"] [diagram on|off|COLOUR]`
///
/// Per `lib/ChordPro/Song.pm:2483-2616`. Bracketed names (`[Name]`)
/// declare a transposable definition (ChordPro 6.100), which has no
/// attributes.
class ChordDefinition {
  /// Creates a new [ChordDefinition].
  const ChordDefinition({
    required this.name,
    required this.raw,
    required this.span,
    this.baseFret,
    this.frets = const [],
    this.fingers = const [],
    this.keys = const [],
    this.display,
    this.format,
    this.copy,
    this.copyall,
    this.diagram,
    this.isTransposable = false,
  });

  /// Chord name being defined (e.g. `G`, `Am/C`). For transposable
  /// definitions the surrounding `[...]` brackets are stripped.
  final String name;

  /// `base-fret N` — base fret offset (1-based); `null` if not given.
  final int? baseFret;

  /// `frets F+` — fret values, in string order. `null` means muted.
  /// Unmodifiable.
  ///
  /// Spec regex (`Song.pm:2528`): `^(?:-?[0-9]+|[-xXN])$`. Negative
  /// integers and the literal characters `-`, `x`, `X`, `N` are all
  /// normalised to `null`.
  final List<int?> frets;

  /// `fingers P+` — finger assignments in string order. Each entry is
  /// either an `int` (digit), a `String` (single letter `A–M`, `O–W`,
  /// `Y`, `Z` per spec), or `null` (muted: `-`, `x`, `X`, `N`).
  final List<Object?> fingers;

  /// `keys K+` — keyboard offsets relative to the root (e.g. `0 4 7`
  /// for a major triad). Added in ChordPro 0.979.
  final List<int> keys;

  /// `display NAME` — replacement chord name to render (5.989).
  final String? display;

  /// `format "FORMAT"` — printf-style format string with `%{...}`
  /// substitutions, without the backslashes that escape them in a
  /// directive (`\%{root}`). The parser does not interpret the format
  /// string.
  final String? format;

  /// `copy NAME` — name of an existing definition to copy
  /// frets/fingers/keys/base-fret from.
  final String? copy;

  /// `copyall NAME` — like [copy] but also copies display + format.
  final String? copyall;

  /// `diagram on|off|COLOUR` — controls diagram visibility (6.010).
  final String? diagram;

  /// Whether the source name was bracketed (`[Name]`), making the
  /// definition transposable. Added in ChordPro 6.100.
  final bool isTransposable;

  /// Original directive value for round-tripping.
  final String raw;

  /// Span covering the original `{define}` / `{chord}` directive.
  final SourceSpan span;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChordDefinition &&
          other.name == name &&
          other.baseFret == baseFret &&
          listEquals(other.frets, frets) &&
          listEquals(other.fingers, fingers) &&
          listEquals(other.keys, keys) &&
          other.display == display &&
          other.format == format &&
          other.copy == copy &&
          other.copyall == copyall &&
          other.diagram == diagram &&
          other.isTransposable == isTransposable &&
          other.raw == raw &&
          other.span == span;

  @override
  int get hashCode => Object.hash(
        name,
        baseFret,
        Object.hashAll(frets),
        Object.hashAll(fingers),
        Object.hashAll(keys),
        display,
        format,
        copy,
        copyall,
        diagram,
        isTransposable,
        raw,
        span,
      );
}

final RegExp _numberRe = RegExp(r'^\d+$');
final RegExp _fingerLetterRe = RegExp(r'^[A-MO-WYZ]$');
final RegExp _mutedRe = RegExp(r'^[-xXN]$');

const Set<String> _keywords = {
  'base-fret',
  'base_fret',
  'frets',
  'fingers',
  'keys',
  'copy',
  'copyall',
  'display',
  'format',
  'diagram',
};

/// Keywords that take exactly one value, mapped to the key they are
/// collected under (`base_fret` is an alias of `base-fret`).
const Map<String, String> _singleValueKeywords = {
  'base-fret': 'base-fret',
  'base_fret': 'base-fret',
  'display': 'display',
  'format': 'format',
  'copy': 'copy',
  'copyall': 'copyall',
  'diagram': 'diagram',
};

/// Parses a `{define}` / `{chord}` value body.
///
/// Returns `null` when the body is not a valid definition:
///
///  - it is empty or names no chord, as in `{define: ""}`;
///  - it has a word that is no keyword, or a keyword without its value;
///  - `base-fret` or one of the `keys` is not a number;
///  - `frets` and `fingers` do not have the same number of positions;
///  - the name is in brackets and attributes follow it.
///
/// A colon separates words like a space, so `{define: A5: frets …}` defines
/// `A5` (`Song.pm:2638`).
/// Spec: https://www.chordpro.org/chordpro/directives-define/
ChordDefinition? parseChordDefinition(
  String value, {
  required SourceSpan span,
}) {
  final tokens = _tokenize(value);
  if (tokens.isEmpty) return null;

  final parsedName = _parseName(tokens.first);
  if (parsedName == null) return null;
  final name = parsedName.name;

  if (parsedName.isTransposable) {
    // "In this case not other attributes may be specified."
    if (tokens.length > 1) return null;
    return ChordDefinition(
      name: name,
      raw: value,
      span: span,
      isTransposable: true,
    );
  }

  final attributes = _readAttributes(tokens);
  if (attributes == null) return null;
  final singles = attributes.singles;
  final frets = attributes.runs['frets'];
  final fingers = attributes.runs['fingers'];
  if (frets != null && fingers != null && frets.length != fingers.length) {
    return null;
  }

  // "The offset must be 1 or higher"; the reference implementation reads a
  // 0 as 1 (Chords.pm:403).
  final baseFret = switch (int.tryParse(singles['base-fret'] ?? '')) {
    0 => 1,
    final offset => offset,
  };
  return ChordDefinition(
    name: name,
    baseFret: baseFret,
    frets: List.unmodifiable((frets ?? const []).map(_parseFret)),
    fingers: List.unmodifiable((fingers ?? const []).map(_parseFinger)),
    keys: List.unmodifiable(
      (attributes.runs['keys'] ?? const []).map(int.parse),
    ),
    display: singles['display'],
    format: singles['format'],
    copy: singles['copy'],
    copyall: singles['copyall'],
    diagram: singles['diagram'],
    raw: value,
    span: span,
  );
}

/// Whether [keyword] accepts [value]. A finger that is neither a number nor
/// a letter is ignored, so any single character stands for a position.
bool _accepts(String keyword, String value) => switch (keyword) {
      'base-fret' || 'keys' => _isNumber(value),
      'frets' =>
        _mutedRe.hasMatch(value) || _isNumber(value.replaceFirst('-', '')),
      'fingers' => value.length == 1 || _isNumber(value),
      _ => true,
    };

/// Whether [value] is a whole number that an [int] can hold.
bool _isNumber(String value) =>
    _numberRe.hasMatch(value) && int.tryParse(value) != null;

/// Reads the attributes after the name, or returns `null` when one of them
/// is invalid. The last repeat of a keyword wins.
({Map<String, String> singles, Map<String, List<String>> runs})?
    _readAttributes(List<String> tokens) {
  final singles = <String, String>{};
  final runs = <String, List<String>>{};
  for (var i = 1; i < tokens.length;) {
    final word = tokens[i].toLowerCase();
    if (!_keywords.contains(word)) return null;
    final singleKey = _singleValueKeywords[word];
    // A single-value keyword takes the next token, whatever it is.
    final values = singleKey == null
        ? _valueRun(tokens, i + 1)
        : tokens.skip(i + 1).take(1).toList();
    final key = singleKey ?? word;
    if (values.isEmpty) return null;
    if (!values.every((value) => _accepts(key, value))) return null;
    if (singleKey == null) {
      runs[key] = values;
    } else {
      singles[key] = values.single;
    }
    i += 1 + values.length;
  }
  return (singles: singles, runs: runs);
}

/// Reads the chord name from [token], stripping `[...]` brackets that mark
/// a transposable definition. Returns `null` when the name is blank.
({String name, bool isTransposable})? _parseName(String token) {
  final isTransposable =
      token.length >= 2 && token.startsWith('[') && token.endsWith(']');
  final name = isTransposable ? token.substring(1, token.length - 1) : token;
  if (name.trim().isEmpty) return null;
  return (name: name, isTransposable: isTransposable);
}

/// Collects the tokens from [start] up to (not including) the next
/// keyword.
List<String> _valueRun(List<String> tokens, int start) => tokens
    .skip(start)
    .takeWhile((token) => !_keywords.contains(token.toLowerCase()))
    .toList();

/// Splits [value] on whitespace and colons, but keeps `"…"`-quoted strings
/// as a single token so `format "..."` survives. A backslash gives the
/// character after it.
List<String> _tokenize(String value) {
  final out = <String>[];
  var i = 0;
  while (i < value.length) {
    final c = value.codeUnitAt(i);
    if (_isSeparator(c)) {
      i++;
      continue;
    }
    final read =
        (c == 0x22 || c == 0x27) ? _readQuoted(value, i) : _readBare(value, i);
    out.add(read.token.replaceAllMapped(_escape, (m) => m[1]!));
    i = read.next;
  }
  return out;
}

final RegExp _escape = RegExp(r'\\(.)');

bool _isSeparator(int c) => c == 0x20 || c == 0x09 || c == 0x3A;

/// Reads a quoted token whose opening quote is at [quoteAt]. Backslash
/// skips the next character; an unterminated quote runs to the end.
({String token, int next}) _readQuoted(String value, int quoteAt) {
  final quote = value.codeUnitAt(quoteAt);
  final start = quoteAt + 1;
  var j = start;
  while (j < value.length && value.codeUnitAt(j) != quote) {
    final escaped = value.codeUnitAt(j) == 0x5C && j + 1 < value.length;
    j += escaped ? 2 : 1;
  }
  return (
    token: value.substring(start, j),
    next: j < value.length ? j + 1 : j,
  );
}

/// Reads the token at [start] that runs to the next separator.
({String token, int next}) _readBare(String value, int start) {
  var i = start;
  while (i < value.length && !_isSeparator(value.codeUnitAt(i))) {
    i++;
  }
  return (token: value.substring(start, i), next: i);
}

/// The number of the fret, or `null` for a string that does not sound.
int? _parseFret(String s) {
  final n = int.tryParse(s);
  return n == null || n < 0 ? null : n;
}

Object? _parseFinger(String s) {
  if (_mutedRe.hasMatch(s)) return null;
  if (_numberRe.hasMatch(s)) return int.parse(s);
  if (_fingerLetterRe.hasMatch(s)) return s;
  return null;
}
