import 'package:chord_pro/src/chord/note_name.dart';

/// Which chord notation system a [Chord] is expressed in.
enum ChordSystem {
  /// Absolute letter chords: `C`, `Am`, `F#maj7`.
  letter,

  /// Nashville number system: `1`, `4m`, `b7`.
  nashville,

  /// Roman numeral system: `I`, `iv`, `V7`.
  roman,
}

/// How to spell a chromatic root note when transposing.
enum AccidentalPreference {
  /// Spell with sharps (`C#`, `D#`, `F#`, `G#`, `A#`).
  sharps,

  /// Spell with flats (`Db`, `Eb`, `Gb`, `Ab`, `Bb`).
  flats,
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
  /// are chords, while `Chorus`, `D.C.` and `Bis` are not. A `/` part that is
  /// no note leaves [bass] `null` but stays in [raw].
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

    final chord = _parseSimple(raw, notesMode: notesMode);
    if (chord != null) return chord;

    // A `/` part that is no bass, such as `C/x`. With a chord in it, as in
    // `C/G D`, the text is more than one chord.
    final end = raw.indexOf('/');
    if (end <= 0) return null;
    final hasChord = raw.substring(end).split(_partSeparator).any((part) {
      final chord = _parseBass(part, notesMode: notesMode);
      return chord != null && _isLetter(chord);
    });
    if (hasChord) return null;
    return _parseSimple(raw.substring(0, end), notesMode: notesMode)
        ?._withBass(null, raw);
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
  /// Letter chords are remapped through the chromatic scale; chords in
  /// other systems are returned unchanged because Nashville and Roman
  /// notation already abstract over key. Returns `this` when the root
  /// is unrecognised. A rootless chord moves by its bass.
  ///
  /// The new name is written with `#` and `b`, whatever the old one used. An
  /// altered degree that would read as a part of the new root is put in
  /// parentheses: `Bbb5` up two semitones is `C(b5)`.
  ///
  /// When [forceCommonKeys] is `true` (mirrors the `keys.force-common`
  /// ChordPro configuration option), roots that result in key signatures
  /// with more than 5 accidentals are substituted with their enharmonic
  /// equivalents: `C#`→`Db`, `D#`→`Eb`, `G#`→`Ab`, `A#`→`Bb`.
  Chord transpose(
    int semitones, {
    AccidentalPreference accidentals = AccidentalPreference.sharps,
    bool forceCommonKeys = false,
  }) {
    if (system != ChordSystem.letter) return this;
    final newRoot = isRootless
        ? root
        : transposeRoot(
            root,
            semitones,
            accidentals: accidentals,
            forceCommonKeys: forceCommonKeys,
          );
    if (newRoot == null) return this;
    final newBass = bass?.transpose(
      semitones,
      accidentals: accidentals,
      forceCommonKeys: forceCommonKeys,
    );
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
/// When [forceCommonKeys] is `true`, roots that produce key signatures
/// with more than 5 accidentals are replaced with their enharmonic
/// equivalents (`C#`→`Db`, `D#`→`Eb`, `G#`→`Ab`, `A#`→`Bb`).
String? transposeRoot(
  String root,
  int semitones, {
  AccidentalPreference accidentals = AccidentalPreference.sharps,
  bool forceCommonKeys = false,
}) {
  final note = NoteName.readFrom(root, allowLowerCase: true);
  if (note == null || note.length != root.length) return null;
  // Dart's `%` always yields a non-negative result for a positive
  // modulus, so this is already in 0..11 for negative [semitones] too.
  final shifted = (note.semitone + semitones) % 12;
  final spelled = accidentals == AccidentalPreference.flats
      ? _semitoneToFlat[shifted]
      : _semitoneToSharp[shifted];
  final result =
      forceCommonKeys ? _forceCommonKeys[spelled] ?? spelled : spelled;
  final isLowerCase = root[0] != root[0].toUpperCase();
  return isLowerCase ? result.toLowerCase() : result;
}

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

const List<String> _semitoneToSharp = [
  'C', 'C#', 'D', 'D#', 'E', 'F', // 0..5
  'F#', 'G', 'G#', 'A', 'A#', 'B', // 6..11
];

const List<String> _semitoneToFlat = [
  'C', 'Db', 'D', 'Eb', 'E', 'F', // 0..5
  'Gb', 'G', 'Ab', 'A', 'Bb', 'B', // 6..11
];

bool _isLetter(Chord chord) => chord.system == ChordSystem.letter;

/// The chord `/B`: a [bass] that is a plain note, and nothing above it.
Chord? _rootless(Chord bass, String raw) =>
    _isLetter(bass) && bass.raw == bass.root
        ? Chord(system: bass.system, root: '', bass: bass, raw: raw)
        : null;

/// Parses the part after the `/`: a note in either case, or a chord.
Chord? _parseBass(String text, {required bool notesMode}) {
  final note = NoteName.readFrom(text, allowLowerCase: true);
  if (note != null && note.length == text.length) {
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

final RegExp _partSeparator = RegExp(r'[/\s]+');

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
