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
/// Returns an empty list when there is no chord, when markup splits its name
/// (`D<sup>aug</sup>`), which the format does not allow, and when a part looks
/// like a chord but cannot be read (`Am/F#G`): a transposition would move only
/// the others.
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

  /// For each bare letter next to a word, which may be the label of a part
  /// (`Verse A`, `E-Bow`), whether it stands in parentheses.
  final _labels = <bool>[];

  /// What stands before the current index, with only spaces and dashes between.
  _Neighbour _before = _Neighbour.other;

  /// Whether a word seems to have chords that cannot be read.
  bool _isUnreadable = false;

  /// The chords of [text], or none when it is not about chords.
  List<_ChordPart> scan() {
    _readWords();
    if (_isUnreadable) return const [];
    if (_chords.isEmpty) return _others.isEmpty ? _degrees : const [];
    // A remark in parentheses says nothing about the chord before it.
    final hasChordOutside = _chords.any((chord) => !chord.isInParentheses);
    bool counts(List<bool> words) =>
        hasChordOutside ? words.contains(false) : words.isNotEmpty;
    // `As` and `Go` are words or chords there, and only one of them moves.
    final isAboutChords = _chords.any((chord) => _isClear(chord.part.chord)) &&
        !_chords.any((chord) => _isLikeAWord(chord.part.chord));
    if (counts(_labels) || counts(_others) && !isAboutChords) return const [];
    return [for (final chord in _chords) chord.part];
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
        if (!_joint.hasMatch(text[i])) _before = _Neighbour.other;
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
      // The number of `Verse 1` and a rest are no label that could move.
      var neighbour = _Neighbour.other;
      if (chord.system != ChordSystem.letter) {
        _degrees.add(part);
      } else if (!name.startsWith('N')) {
        // `N.C.` between chords is a rest.
        _chords.add((part: part, isInParentheses: isInParentheses));
        if (!_isClear(chord)) neighbour = _Neighbour.bareName;
      }
      _addNeighbour(neighbour, isInParentheses: isInParentheses);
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
    final word = text.substring(start, end);
    final isWord = _isWord(word);
    if (isWord) _others.add(isInParentheses);
    _addNeighbour(
      isWord ? _Neighbour.word : _Neighbour.other,
      isInParentheses: isInParentheses,
    );
    final isAfterSlash = start > 1 &&
        text[start - 1] == '/' &&
        !_separator.hasMatch(text[start - 2]);
    _isUnreadable = _isUnreadable ||
        isAfterSlash && _noteLetter.hasMatch(word) ||
        _hasChordInside(word);
    return end;
  }

  void _addNeighbour(_Neighbour next, {required bool isInParentheses}) {
    final both = {_before, next};
    if (both.containsAll(const [_Neighbour.word, _Neighbour.bareName])) {
      _labels.add(isInParentheses);
    }
    _before = next;
  }

  /// Whether [word] is no chord but seems to hold one: `F#G`, `riff!Am7`.
  bool _hasChordInside(String word) =>
      !_daCapo.hasMatch(word) &&
      (_sharpInWord.hasMatch(word) ||
          word.split(_symbols).any(_looksLikeChord));

  bool _looksLikeChord(String word) {
    if (word.isEmpty || word.length > _longestName) return false;
    // Each place is looked at once, however many chords lead to it.
    final starts = {0};
    for (var start = 0; start < word.length; start++) {
      if (starts.contains(start) && _hasChordAt(start, word, starts)) {
        return true;
      }
    }
    return false;
  }

  /// Whether a chord stands at [start] of [word]. If not, adds to [starts]
  /// where another one may start.
  bool _hasChordAt(int start, String word, Set<int> starts) {
    if (_isChord(word.substring(start))) return true;
    for (var i = start + 1; i < word.length; i++) {
      final startsWithChord = _isChord(word.substring(start, i));
      if (startsWithChord && _isGlued(word, start, i)) return true;
      // `riffAm` and `GA`, but not `CODA`.
      final isStart = _noteLetter.hasMatch(word[i]) &&
          (startsWithChord || !_upperCase.hasMatch(word[i - 1]));
      if (isStart) starts.add(i);
    }
    return false;
  }

  /// Whether the chord from [start] to [end] of [word] is more than the first
  /// letter of a word: `Am7stop` and `AmStop`, but not `Amen`.
  bool _isGlued(String word, int start, int end) =>
      !_letter.hasMatch(word[end - 1]) ||
      end > start + 1 && _upperCase.hasMatch(word[end]);

  bool _isChord(String name) =>
      Chord.tryParse(name, notesMode: notesMode)?.system == ChordSystem.letter;
}

/// What a part of a bracket means for a bare letter next to it.
enum _Neighbour { word, bareName, other }

/// Longer than any chord name, so that a long text is read in linear time.
const int _longestName = 40;

/// Whether [name] has a parenthesis without its other half: `C(b5` or `C)(A`.
bool _hasOpenParenthesis(String name) {
  var depth = 0;
  for (var i = 0; i < name.length && depth >= 0; i++) {
    if (name[i] == '(') depth++;
    if (name[i] == ')') depth--;
  }
  return depth != 0;
}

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

/// What joins a word and the label of a part: `Part A`, `E-Bow`.
final RegExp _joint = RegExp(r'[\s–—-]');

final RegExp _letter = RegExp(r'\p{L}', unicode: true);

final RegExp _noLetter = RegExp(r'\P{L}', unicode: true);

final RegExp _noteLetter = RegExp('^[A-H]');

/// `F#g`, but not the `riff#2` of a remark.
final RegExp _sharpInWord = RegExp(r'\p{L}[#♯♭](?!\d)', unicode: true);

/// `D.C.` is not two chords but "da capo", and `D.S.` is "dal segno".
final RegExp _daCapo = RegExp(r'^\P{L}*D\.[CS]\P{L}*$', unicode: true);

final RegExp _upperCase = RegExp(r'\p{Lu}', unicode: true);

/// What no chord name has inside.
final RegExp _symbols = RegExp(r'[^\p{L}\p{N}#♯♭+^°⁰]+', unicode: true);

final RegExp _count = RegExp(r'^\d*x\d*$', caseSensitive: false);

/// An altered degree, which in notes mode looks like the chord `b`.
final RegExp _degree = RegExp(r'^[#b♯♭]\d');

final RegExp _clearName = RegExp(
  '[#♯♭+^°⁰øØΔ]|[5679]|1[13]|(?:^|/)[A-H]b'
  // The Dutch names but `As` and `Es`.
  '|^(?:[CDFGA]is|[CDEGAB]es)'
  r'|^[A-H]s?(?:mi?|min|maj|dim|aug|sus|add)(?!\p{L})',
  unicode: true,
);
