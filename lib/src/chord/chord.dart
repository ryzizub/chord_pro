import 'package:chord_pro/src/chord/note_name.dart';
import 'package:chord_pro/src/chord/spelling.dart';

/// Which chord notation system a [Chord] is expressed in.
enum ChordSystem {
  /// Absolute letter chords: `C`, `Am`, `F#maj7`.
  letter,

  /// Nashville number system: `1`, `4m`, `b7`.
  nashville,

  /// Roman numeral system: `I`, `iv`, `V7`.
  roman,
}

/// A parsed chord.
///
/// [tryParse] reads one from its name; [raw] is that name as written.
class Chord {
  /// Creates a new [Chord].
  const Chord({
    required this.system,
    required this.root,
    required this.raw,
    this.quality,
    this.extension,
    this.bass,
  });

  /// Notation system the chord is expressed in.
  final ChordSystem system;

  /// Root of the chord as written (e.g. `C`, `F#`, `Bes`, `1`, `IV`).
  ///
  /// Empty when the chord [isRootless], and the whole marker (`NC`, `N.C.`)
  /// when it stands for no chord.
  final String root;

  /// Whether this is only a [bass], such as `/B` in a bass run.
  bool get isRootless => root.isEmpty;

  /// Optional quality marker (`m`, `maj`, `dim`, `aug`, `sus2`, ...).
  final String? quality;

  /// Everything after the quality, verbatim (e.g. `7`, `b9`, `11`).
  ///
  /// The ChordPro spec does not define a grammar for what follows the
  /// quality, so the remainder is captured as a single string rather than
  /// split into parts. `null` when the chord has nothing after its
  /// quality.
  final String? extension;

  /// Bass note for slash chords (e.g. `G/B` → bass root `B`), which may be
  /// written in lower case (`G/b`).
  final Chord? bass;

  /// The original unparsed chord string.
  final String raw;

  /// Attempts to parse [raw].
  ///
  /// Returns `null` if [raw] is not a chord name; never throws.
  ///
  /// A root may be written with `#`, `b`, `♯` or `♭` (also doubled), as a
  /// Dutch name (`Cis`, `Es`, `Bes`) or as the German `H`. What follows it is
  /// free as long as every word in it belongs to a chord name (`m`, `maj`,
  /// `sus`, `dim`, `alt`, …) or stands in parentheses. So `C7(b9)` and `G x2`
  /// are chords, while `Chorus`, `D.C.` and `Bis` are not. Neither is a text
  /// with more than one chord, such as `G C` or `G (C)`. A `/` part that looks
  /// like no note, such as the one of `C/riff`, leaves [bass] `null` but stays
  /// in [raw].
  ///
  /// When [notesMode] is `true` (mirrors the `settings.notes` config option),
  /// lowercase `a`–`h` are accepted as letter-system root notes in addition to
  /// the standard uppercase `A`–`H`. They stay in lowercase when transposed.
  ///
  /// Spec: <https://www.chordpro.org/chordpro/chordpro-chords/>
  static Chord? tryParse(String raw, {bool notesMode = false}) {
    if (raw.isEmpty) return null;
    if (_isWhitespace(raw.codeUnitAt(0))) return null;

    // No-chord (rest) marker.
    if (raw == 'NC' || raw == 'N.C.' || raw == 'N.C') {
      return Chord(system: ChordSystem.letter, root: raw, raw: raw);
    }

    if (_hasChordInParentheses(raw, notesMode: notesMode)) return null;

    // The bass is what follows the last `/` (Parser.pm:216), so that the
    // `/9` of `C6/9` stays a part of the chord.
    final slash = raw.lastIndexOf('/');
    final bass = slash < 0
        ? null
        : _parseBass(raw.substring(slash + 1), notesMode: notesMode);
    if (bass != null) {
      final head = raw.substring(0, slash);
      if (head.isEmpty) return _rootless(bass, raw);
      final chord = _parseSimple(head, notesMode: notesMode);
      if (chord != null && _isLetter(chord) == _isLetter(bass)) {
        return chord._withBass(bass, raw);
      }
    }

    return _parseSimple(raw, notesMode: notesMode) ??
        _parseBeforeSlash(raw, notesMode: notesMode);
  }

  Chord _withBass(Chord? bass, String raw) => Chord(
        system: system,
        root: root,
        quality: quality,
        extension: extension,
        bass: bass,
        raw: raw,
      );

  /// Transposes the chord by [semitones].
  ///
  /// Chords in other systems than letters are returned unchanged because
  /// Nashville and Roman notation already abstract over key. So is a chord
  /// whose root is unrecognised, and any chord when [semitones] is 0 and no
  /// other argument asks for a new name. A rootless chord moves by its bass.
  ///
  /// The new names are those that a musician expects in the new key, when
  /// [key] says in which one the chord stands: `Eb` in `C` is `Bb` in G.
  /// Without a [key], or with one that cannot be read, they have sharps when
  /// [semitones] is positive and flats when it is negative. A bass is named
  /// from its chord: `Ab/C` is `A/C#`, not `A/Db`.
  ///
  /// With [accidentals] every root and bass is written in sharps or in flats.
  ///
  /// When [forceCommonKeys] is `true` (mirrors the `keys.force-common`
  /// ChordPro configuration option), a [key] that has more than six
  /// accidentals after the move is replaced by its common name, and the chord
  /// follows it: `G` in `C` up three semitones is `Bb` in E flat, also when
  /// [accidentals] asks for sharps. It does nothing without a [key].
  ///
  /// The new name is written with `#` and `b`, whatever the old one used. An
  /// altered degree that would read as a part of the new root is put in
  /// parentheses: `Bbb5` up two semitones is `C(b5)`.
  ///
  /// Spec: <https://www.chordpro.org/chordpro/keys_and_transpositions/>
  Chord transpose(
    int semitones, {
    AccidentalPreference? accidentals,
    bool forceCommonKeys = false,
    String? key,
  }) {
    if (system != ChordSystem.letter) return this;
    final spelling = Spelling(
      semitones,
      key: key,
      accidentals: accidentals,
      forceCommonKeys: forceCommonKeys,
    );
    return spelling.isUnchanged ? this : _respelled(spelling);
  }

  Chord _respelled(Spelling spelling) {
    final note = _noteOf(root);
    if (note == null && !isRootless) return this;
    final newNote =
        note == null ? null : spelling.root(note, isDiminished: _isDiminished);
    final newRoot = newNote == null ? '' : _inCaseOf(root, newNote);
    final newBass = _respelledBass(spelling, note, newNote);
    final name = '$root${quality ?? ''}${extension ?? ''}';
    // A bass that did not parse is not on [bass]; carry the `/…` part of
    // [raw] over verbatim so transposition does not drop it.
    final bassPart = newBass != null
        ? '/${newBass.raw}'
        : raw.startsWith(name)
            ? raw.substring(name.length)
            : '';
    final newExtension =
        quality == null ? _separateFromRoot(newRoot, extension) : extension;
    return Chord(
      system: system,
      root: newRoot,
      quality: quality,
      extension: newExtension,
      bass: newBass,
      raw: '$newRoot${quality ?? ''}${newExtension ?? ''}$bassPart',
    );
  }

  Chord? _respelledBass(Spelling spelling, NoteName? root, NoteName? newRoot) {
    final bass = this.bass;
    // A bass that is a chord of its own (`D/Am7`) has a root to name.
    final note = bass == null || !_isNote(bass) ? null : _noteOf(bass.root);
    if (bass == null || note == null) return bass?._respelled(spelling);
    final newNote = root == null || newRoot == null
        ? spelling.loneBass(note)
        : spelling.bass(
            note,
            root: root,
            newRoot: newRoot,
            isAugmented: _isAugmented,
          );
    final name = _inCaseOf(bass.root, newNote);
    return Chord(
      system: bass.system,
      root: name,
      extension: bass.extension,
      raw: '$name${bass.extension ?? ''}',
    );
  }

  bool get _isDiminished =>
      const {'dim', '0', '°', 'o', 'h', 'ø'}.contains(quality) ||
      const {'m', 'mi', 'min', 'minor', '-'}.contains(quality) &&
          (extension ?? '').startsWith(_flatFifth);

  bool get _isAugmented =>
      quality == 'aug' ||
      quality == '+' ||
      (extension ?? '').contains(_sharpFifth);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Chord &&
          other.system == system &&
          other.root == root &&
          other.quality == quality &&
          other.extension == extension &&
          other.bass == bass &&
          other.raw == raw;

  @override
  int get hashCode => Object.hash(system, root, quality, extension, bass, raw);

  @override
  String toString() => raw;
}

/// Transposes a single root spelling such as `F#` or `Bb` by
/// [semitones], returning the transposed spelling or `null` when
/// [root] is not a recognised letter root.
///
/// Unicode accidentals (`♯`/`♭`), double accidentals (`F##`), Dutch names
/// (`Cis`, `Es`, `Bes`) and German `H` (= B natural) are accepted on input.
/// The result is written with `#` or `b`, and in lower case when [root] is.
///
/// Without [accidentals] it has a sharp when [semitones] is positive and a
/// flat when it is negative, and a [root] that does not move stays as it is.
///
/// When [forceCommonKeys] is `true`, roots that produce key signatures
/// with more than 5 accidentals are replaced with their enharmonic
/// equivalents (`C#`→`Db`, `D#`→`Eb`, `G#`→`Ab`, `A#`→`Bb`).
String? transposeRoot(
  String root,
  int semitones, {
  AccidentalPreference? accidentals,
  bool forceCommonKeys = false,
}) {
  final note = _noteOf(root);
  if (note == null) return null;
  final spelling = Spelling(semitones, accidentals: accidentals);
  final isUnchanged = spelling.isUnchanged;
  final moved = isUnchanged ? note.name : spelling.loneBass(note).name;
  final name = (forceCommonKeys ? _forceCommonKeys[moved] : null) ??
      (isUnchanged ? root : moved);
  return root[0] == root[0].toUpperCase() ? name : name.toLowerCase();
}

/// The note that [text] names from start to end, or `null`.
NoteName? _noteOf(String text) {
  final note = NoteName.readFrom(text, allowLowerCase: true);
  return note?.length == text.length ? note : null;
}

/// The name of [note], in lower case when [before] is.
String _inCaseOf(String before, NoteName note) =>
    before[0] == before[0].toUpperCase() ? note.name : note.name.toLowerCase();

/// `7b5`, `(b5)`, `7-5`: what makes a minor chord half-diminished.
final RegExp _flatFifth = RegExp(r'7?\(?[b♭-]5');

/// `7#5`, `(+5)`, `7+`: what makes a chord augmented.
final RegExp _sharpFifth = RegExp(r'[#♯+]5|\+$');

/// Enharmonic substitutions applied when `forceCommonKeys=true`.
///
/// Replaces roots with more than 5 accidentals in their key signature
/// with the equivalent flat spelling (≤5 accidentals). Only sharp roots
/// are affected; flat results from the chromatic table are already ≤6
/// accidentals and no simpler enharmonic exists.
const Map<String, String> _forceCommonKeys = {
  'C#': 'Db', // 7♯ → 5♭
  'D#': 'Eb', // 9♯ → 3♭
  'G#': 'Ab', // 8♯ → 4♭
  'A#': 'Bb', // 10♯ → 2♭
};

bool _isLetter(Chord chord) => chord.system == ChordSystem.letter;

/// The chord `/B`: a [bass] that is a plain note, and nothing above it.
Chord? _rootless(Chord bass, String raw) => _isLetter(bass) && _isNote(bass)
    ? Chord(system: bass.system, root: '', bass: bass, raw: raw)
    : null;

/// Whether [bass] is a plain note, at most with a remark after it: `B x2`.
bool _isNote(Chord bass) =>
    bass.quality == null && !_chordSuffix.hasMatch(bass.extension ?? '');

/// The start of what makes a chord of a note: `7`, `b9` or `M7`, but not `x2`.
final RegExp _chordSuffix = RegExp(r'^(?!\d*x)[\p{L}\p{N}#♯♭]', unicode: true);

/// Parses the part after the `/`: a note in either case, or a chord.
Chord? _parseBass(String text, {required bool notesMode}) {
  if (_noteOf(text) != null) {
    return Chord(system: ChordSystem.letter, root: text, raw: text);
  }
  return _parseSimple(text, notesMode: notesMode);
}

/// Parses a chord without a bass, trying each notation system in turn.
///
/// Letters come first: in notes mode the `b` of `b7` is a root, not a flat.
Chord? _parseSimple(String text, {required bool notesMode}) {
  final note = NoteName.readFrom(text, allowLowerCase: notesMode);
  return _chordOf(ChordSystem.letter, text, note?.length) ??
      _chordOf(
        ChordSystem.nashville,
        text,
        _nashvilleRoot.matchAsPrefix(text)?.end,
      ) ??
      _chordOf(ChordSystem.roman, text, _romanRoot.matchAsPrefix(text)?.end);
}

/// The chord [text] whose root ends at [rootEnd], or `null` when there is no
/// root or when a word follows it that no chord name has.
Chord? _chordOf(ChordSystem system, String text, int? rootEnd) {
  if (rootEnd == null) return null;
  final rest = text.substring(rootEnd);
  if (!_suffix.hasMatch(rest)) return null;
  final quality = _qualityOf(rest);
  final extension = rest.substring(quality?.length ?? 0);
  return Chord(
    system: system,
    root: text.substring(0, rootEnd),
    quality: quality,
    extension: extension.isEmpty ? null : extension,
    raw: text,
  );
}

/// Puts the altered degree at the start of [extension] in parentheses when
/// it would otherwise read as an accidental of [root].
String? _separateFromRoot(String root, String? extension) {
  if (extension == null || root.isEmpty) return extension;
  final joined = NoteName.readFrom('$root$extension', allowLowerCase: true);
  if (joined?.length == root.length) return extension;
  return extension.replaceFirstMapped(
    _leadingAlteration,
    (degree) => '(${degree[0]})',
  );
}

/// Parses a chord with a `/` part that is no bass, such as `C/x`.
///
/// Returns `null` when that part may hold a chord, as in `C/G D`, or in `D/F#G`
/// where it cannot be read. Only the root would move then.
Chord? _parseBeforeSlash(String text, {required bool notesMode}) {
  final end = text.indexOf('/');
  if (end <= 0) return null;
  final rest = text.substring(end);
  if (_noteLike.hasMatch(rest)) return null;
  final hasChord = rest.split(_partSeparator).any((part) {
    final chord = _parseBass(part, notesMode: notesMode);
    return chord != null && _isLetter(chord);
  });
  if (hasChord) return null;
  return _parseSimple(text.substring(0, end), notesMode: notesMode)
      ?._withBass(null, text);
}

/// Whether [text] has a second chord in parentheses, as `G (C)` has.
bool _hasChordInParentheses(String text, {required bool notesMode}) =>
    _parentheses.allMatches(text).any(
          (group) => group[1]!.split(_partSeparator).any((part) {
            if (_alteration.hasMatch(part)) return false;
            final chord = _parseSimple(part, notesMode: notesMode);
            return chord != null && _isLetter(chord);
          }),
        );

final RegExp _parentheses = RegExp(r'\(([^()]*)\)');

/// `b5` or `#9`, which is no chord `b` in notes mode.
final RegExp _alteration = RegExp(r'^[#b♯♭]\d');

final RegExp _partSeparator = RegExp(r'[^\p{L}\p{N}#♯♭]+', unicode: true);

/// A letter that names a note, or one with an accidental: `F#g`.
final RegExp _noteLike = RegExp(r'[A-H]|\p{L}[#♯♭]', unicode: true);

final RegExp _leadingAlteration = RegExp(r'^[#b♯♭]+\d*');

final RegExp _nashvilleRoot = RegExp('[#b♯♭]?[1-7]');

/// `I` to `VII` in either case, as in the reference (Parser.pm:668).
final RegExp _romanRoot =
    RegExp('[#b♯♭]?(?:viii?|iii|ii|iv|vi|v|i)', caseSensitive: false);

/// Words that occur in chord names, in any case.
const List<String> _chordWords = [
  'major', 'maj', 'minor', 'min', 'mi', 'dur', 'moll', //
  'diminished', 'dim', 'augmented', 'aug', 'suspended', 'sus', //
  'altered', 'alt', 'dominant', 'dom', 'add', 'omit', //
];

String _inAnyCase(String word) =>
    word.split('').map((c) => '[$c${c.toUpperCase()}]').join();

/// What may follow a root.
///
/// Every letter must belong to a word of a chord name. Digits, signs and
/// anything in parentheses are free, because no word is made of them. The
/// reference knows a closed list (`$additions_maj`, Parser.pm:320), which
/// has no `C(b9)` and no `CM7`, and takes any text when it transposes, which
/// turns `[Chorus]` into `[Dhorus]`.
///
/// No two alternatives start with the same text and both go on, so that a
/// long text cannot make the search slow.
final RegExp _suffix = RegExp(
  '^'
  // One letter for the quality, right after the root.
  r'(?:[mMoh]|[mM][aA](?!\p{L}))?'
  '(?:'
  '${_chordWords.map(_inAnyCase).join('|')}'
  // `ma7`, `no3`, `7M`, `j7`, `x2`, `b9`, `7th`, `2x`, `6/9`
  r'|(?:[mM][aA]|[nN][oO])(?=\d)|M(?!\p{L})|[jx](?=\d)|b(?=b?\d)'
  r'|\d(?:th|x)(?!\p{L})|\d/(?=\d)'
  // Signs that Unicode counts as letters.
  '|[øØΔδº]'
  r'|\([^()]*\)|\((?![^()]*\))|[^\p{L}(/]'
  r')*$',
  unicode: true,
);

bool _isWhitespace(int c) => c == 0x20 || c == 0x09;

/// The quality at the start of [suffix], the text after a root.
String? _qualityOf(String suffix) {
  for (final quality in _qualities) {
    if (!suffix.startsWith(quality)) continue;
    // `Cmadd9` is minor with an added ninth and `Comit5` leaves out a fifth.
    final isShort = quality == 'ma' || quality == 'o';
    if (isShort && _letter.matchAsPrefix(suffix, quality.length) != null) {
      continue;
    }
    return quality;
  }
  return null;
}

final RegExp _letter = RegExp(r'\p{L}', unicode: true);

// Order matters: longer prefixes come first so `min` wins over `mi`,
// `dim` over `d`, etc.
//
// Spec-listed (per chordpro.org/chordpro/chordpro-chords/):
//   `m`, `mi`, `min`, `-` (minor)
//   `maj`, `^` (major; `^` is the spec-defined alternate for `maj`)
//   `dim`, `0` (diminished; `0` is literal digit zero)
//   `h` (half-diminished)
//   `aug`, `+` (augmented)
//   `sus`, `sus2`, `sus4`, `add`
//
// Non-spec extensions kept for ergonomic reasons:
//   `major`, `ma`, `minor` (other ways to write `maj` and `min`)
//   `ø` (common half-diminished glyph)
//   `°`, `o` (common diminished signs)
const List<String> _qualities = [
  'major', // non-spec
  'maj',
  'minor', // non-spec
  'min',
  'mi',
  'ma', // major (non-spec), as in `Cma7`
  'sus2',
  'sus4',
  'sus',
  'aug',
  '+', // augmented (spec alternate for `aug`)
  'dim',
  'add',
  'ø', // half-diminished (non-spec; `h` is the spec marker)
  '°', // diminished (non-spec; `0` and `dim` are spec)
  'o', // diminished (non-spec), as in `Co7`
  '^', // major (spec alternate for `maj`)
  'm',
  'h', // half-diminished (spec)
  '0', // diminished (spec; literal zero)
  '-',
];
