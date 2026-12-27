import 'dart:math';

import 'package:chord_pro/src/chord/chord.dart';

/// Finds the chords in [text], the content of a `[…]` bracket.
///
/// A bracket usually is one chord. It may also have markup (`<b>C</b>`),
/// parentheses (`(C)`), several chords (`G C`, `C-G`, `C/G/E`) or a remark
/// (`G (hold)`, `Am riff`).
///
/// Next to other words only a chord that no word looks like is taken for one:
/// `Am riff` has a chord, `C stop` and `A tempo` have none. Words in
/// parentheses do not count.
///
/// Returns an empty list when there is no chord, or when markup splits its
/// name (`D<sup>aug</sup>`), which the format does not allow.
///
/// Spec: <https://www.chordpro.org/chordpro/chordpro-markup/>
List<Chord> findChords(String text, {bool notesMode = false}) {
  final whole = Chord.tryParse(text, notesMode: notesMode);
  if (whole != null) return [whole];

  final plain = _PlainText(text);
  final parts = _ChordScanner(plain.text, notesMode: notesMode).scan();
  final isSplit = parts.any((part) => plain.isSplit(part.start, part.end));
  return isSplit ? const [] : [for (final part in parts) part.chord];
}

/// Puts the names of the chords [to] into [text] in place of those of [from],
/// which [text] holds in the same order.
///
/// Goes by the names and does not read [text] again: after a transposition
/// `B riff` may come from `Bb riff`, which has a chord while the other one
/// has none. Returns only the names of [to] when [text] does not hold [from].
String replaceChords(String text, List<Chord> from, List<Chord> to) {
  final plain = _PlainText(text);
  final out = StringBuffer();
  var written = 0;
  var next = 0;
  for (final (index, chord) in from.indexed) {
    final start = _indexOfName(plain.text, chord.raw, next);
    if (start < 0) return to.map((chord) => chord.raw).join(' ');
    next = start + chord.raw.length;
    out
      ..write(text.substring(written, plain.indexes[start]))
      ..write(to[index].raw);
    written = plain.indexes[next - 1] + 1;
  }
  out.write(text.substring(written));
  return out.toString();
}

/// Where [name] stands in [text] from index [from] on and not as a part of a
/// longer word, or -1.
int _indexOfName(String text, String name, int from) {
  var start = text.indexOf(name, from);
  while (start >= 0) {
    final end = start + name.length;
    final startsWord = start == 0 || _separator.hasMatch(text[start - 1]);
    final endsWord = end == text.length ||
        _separator.hasMatch(text[end]) ||
        name.endsWith(')');
    if (startsWord && endsWord) return start;
    start = text.indexOf(name, start + 1);
  }
  return -1;
}

/// A text without its markup tags.
class _PlainText {
  factory _PlainText(String source) {
    final text = StringBuffer();
    final indexes = <int>[];
    var from = 0;
    void addUpTo(int end) {
      text.write(source.substring(from, end));
      indexes.addAll([for (var i = from; i < end; i++) i]);
    }

    for (final tag in _tag.allMatches(source)) {
      addUpTo(tag.start);
      from = tag.end;
    }
    addUpTo(source.length);
    return _PlainText._(text.toString(), indexes);
  }

  const _PlainText._(this.text, this.indexes);

  final String text;

  /// Where each code unit of [text] stands in the source.
  final List<int> indexes;

  /// Whether a tag stands inside of the part from [start] up to [end].
  bool isSplit(int start, int end) =>
      indexes[end - 1] - indexes[start] != end - 1 - start;
}

/// A chord in a text, from index `start` up to `end`.
typedef _ChordPart = ({int start, int end, Chord chord});

/// Splits a text without markup into chords and other words.
class _ChordScanner {
  _ChordScanner(this.text, {required this.notesMode});

  final String text;
  final bool notesMode;

  /// The letter chords, and whether each stands in parentheses.
  final _chords = <({_ChordPart part, bool isInParentheses})>[];

  /// Nashville and Roman chords. Next to letter chords they are only digits.
  final _degrees = <_ChordPart>[];

  /// For each word that is no chord whether it stands in parentheses.
  final _others = <bool>[];

  /// The chords of [text], or none when it is not about chords.
  List<_ChordPart> scan() {
    _readWords();
    if (_chords.isEmpty) return _others.isEmpty ? _degrees : const [];
    // A remark in parentheses says nothing about the chord before it.
    final hasChordOutside = _chords.any((chord) => !chord.isInParentheses);
    final hasOtherWords =
        hasChordOutside ? _others.contains(false) : _others.isNotEmpty;
    if (hasOtherWords && !_chords.any((chord) => _isClear(chord.part.chord))) {
      return const [];
    }
    return [
      for (final chord in _chords)
        if (_others.isEmpty || !_isLikeAWord(chord.part.chord)) chord.part,
    ];
  }

  void _readWords() {
    var depth = 0;
    var i = 0;
    while (i < text.length) {
      final end = _readChord(i, isInParentheses: depth > 0);
      if (end != null) {
        i = end;
      } else if (_separator.hasMatch(text[i])) {
        if (text[i] == '(') depth++;
        if (text[i] == ')') depth--;
        i++;
      } else {
        i = _readOther(i, isInParentheses: depth > 0);
      }
    }
  }

  /// Reads the longest chord name at [start] and returns where it ends, or
  /// `null` when there is none.
  int? _readChord(int start, {required bool isInParentheses}) {
    // `/B` is a chord of its own at the start of a word only.
    if (text[start] == '/' && !_isWordStart(start)) return null;
    for (final end in _possibleEnds(start)) {
      final name = text.substring(start, end);
      if (notesMode && isInParentheses && _degree.hasMatch(name)) return null;
      final chord = Chord.tryParse(name, notesMode: notesMode);
      if (chord == null) continue;
      final part = (start: start, end: end, chord: chord);
      if (chord.system != ChordSystem.letter) {
        _degrees.add(part);
      } else if (!name.startsWith('N')) {
        // `N.C.` between chords is a rest.
        _chords.add((part: part, isInParentheses: isInParentheses));
      }
      return end;
    }
    return null;
  }

  bool _isWordStart(int index) =>
      index == 0 || text[index - 1] == '(' || text[index - 1].trim().isEmpty;

  /// Where a chord name that starts at [start] may end, the longest one first.
  Iterable<int> _possibleEnds(int start) sync* {
    final last = min(text.length, start + _longestName);
    final space = text.substring(start, last).indexOf(_space);
    for (var end = space < 0 ? last : start + space; end > start; end--) {
      final isBoundary = end == text.length ||
          text[end - 1] == ')' ||
          _separator.hasMatch(text[end]);
      if (!isBoundary || _trailing.hasMatch(text[end - 1])) continue;
      if (_hasOpenParenthesis(text.substring(start, end))) continue;
      yield end;
    }
  }

  /// Reads the word at [start], which is no chord, and returns where it ends.
  int _readOther(int start, {required bool isInParentheses}) {
    final separator = text.indexOf(_separator, start);
    final end = separator < 0 ? text.length : separator;
    if (_isWord(text.substring(start, end))) _others.add(isInParentheses);
    return end;
  }
}

/// Longer than any chord name, so that a long text is read in linear time.
const int _longestName = 40;

bool _hasOpenParenthesis(String name) =>
    '('.allMatches(name).length != ')'.allMatches(name).length;

/// Whether [text] says more than a count does: `riff`, but not `x2` or `%`.
bool _isWord(String text) =>
    _letter.hasMatch(text) && !_count.hasMatch(text) && !_degree.hasMatch(text);

/// Whether the name of [chord] cannot be a word or the label of a part, as
/// `A`, `A2`, `A/B`, `Go` and `As` can.
bool _isClear(Chord chord) {
  if (_clearName.hasMatch(chord.raw)) return true;
  final bass = chord.bass?.raw.toUpperCase().codeUnitAt(0);
  return bass != null &&
      !chord.isRootless &&
      bass != chord.root.toUpperCase().codeUnitAt(0) + 1;
}

/// Whether the name of [chord] is also a word: `Do`, `Go`, `As`, `Es`.
bool _isLikeAWord(Chord chord) =>
    chord.raw.length > 1 && !_isClear(chord) && !_noLetter.hasMatch(chord.raw);

final RegExp _tag = RegExp('</?[a-zA-Z][^<>]*>');

final RegExp _space = RegExp(r'\s');

/// What may stand between two chords.
final RegExp _separator = RegExp(r'[\s,;:|/~<>=&→←–—()-]');

/// Separators that never end a chord name. `C-` is C minor.
final RegExp _trailing = RegExp('[,;:|/~<>=&→←–—(]');

final RegExp _letter = RegExp(r'\p{L}', unicode: true);

final RegExp _noLetter = RegExp(r'\P{L}', unicode: true);

final RegExp _count = RegExp(r'^\d*x\d*$', caseSensitive: false);

/// An altered degree, which in notes mode looks like the chord `b`.
final RegExp _degree = RegExp(r'^[#b♯♭]\d');

final RegExp _clearName = RegExp(
  '[#♯♭+^°⁰øØΔ]|[5679]|1[13]|(?:^|/)[A-H]b'
  r'|^[A-H](?:mi?|min|maj|dim|aug|sus|add)(?!\p{L})',
  unicode: true,
);
