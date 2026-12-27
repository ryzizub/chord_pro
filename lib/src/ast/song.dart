import 'package:chord_pro/src/ast/diagrams_setting.dart';
import 'package:chord_pro/src/ast/formatting.dart';
import 'package:chord_pro/src/ast/line.dart';
import 'package:chord_pro/src/ast/metadata.dart';
import 'package:chord_pro/src/ast/section.dart';
import 'package:chord_pro/src/ast/song_pitch.dart';
import 'package:chord_pro/src/ast/titles_alignment.dart';
import 'package:chord_pro/src/chord/chord.dart';
import 'package:chord_pro/src/chord/chord_definition.dart';
import 'package:chord_pro/src/chord/note_name.dart';
import 'package:chord_pro/src/directive/directive.dart';
import 'package:chord_pro/src/inline/inline_token.dart';
import 'package:chord_pro/src/source/source_span.dart';
import 'package:chord_pro/src/util/equality.dart';

/// A parsed ChordPro song.
class Song {
  /// Creates a new [Song].
  const Song({
    required this.metadata,
    this.directives = const [],
    this.sections = const [],
    this.chordDefinitions = const [],
    this.formatting = const FormattingSettings(),
    this.tocSuppressed = false,
    this.titlesAlignment,
    this.diagrams,
    this.pitchChanges = const [],
  });

  /// Structured metadata collected from the song's directives.
  final Metadata metadata;

  /// Sections in source order (loose text, verses, choruses, tabs, …).
  ///
  /// Includes sections whose start directive carried an inactive
  /// selector; those are flagged with [Section.isSelectorSuppressed] so
  /// nothing is lost for re-emission. Renderers that honour selectors
  /// should iterate [activeSections] instead.
  final List<Section> sections;

  /// Chord definitions declared via `{define}` / `{chord}`.
  final List<ChordDefinition> chordDefinitions;

  /// All directives that belonged to this song, in source order.
  ///
  /// Preserved losslessly so future stages can render or re-emit the
  /// document without re-parsing.
  final List<Directive> directives;

  /// Document-wide font/size/colour settings.
  final FormattingSettings formatting;

  /// `true` when the song should be omitted from the table of
  /// contents (set by the preceding `{ns toc=no}` /
  /// `{new_song toc=false|0}`, ChordPro 6.040). Always `false` for
  /// the first song in a document.
  final bool tocSuppressed;

  /// Set by the `{titles}` directive (legacy/deprecated alignment
  /// hint for the title block). `null` when no `{titles}` directive
  /// was seen or its value did not match `left|center|right`.
  final TitlesAlignment? titlesAlignment;

  /// Last-seen `{diagrams}` (or `{g}` alias) setting.
  ///
  /// `null` when the song has no `{diagrams}` directive — callers
  /// should treat that as "use the renderer's default".
  final DiagramsSetting? diagrams;

  /// The key, capo and transposition after each `{key}`, `{capo}` and
  /// `{transpose}` that applies, in source order.
  ///
  /// Directives with an inactive selector are left out, as are those inside a
  /// section that is suppressed. Use [pitchAt] to find the one for a line.
  final List<SongPitch> pitchChanges;

  /// The key, capo and transposition in effect at [span], such as the
  /// `Line.span` of a line or the `Section.span` of a chorus recall.
  ///
  /// The chords of the song are as written: `{transpose}` is not applied to
  /// them. A line sounds [SongPitch.transposition] semitones higher than its
  /// chords say, plus the frets of [SongPitch.capo].
  SongPitch pitchAt(SourceSpan span) {
    var pitch = const SongPitch();
    for (final change in pitchChanges) {
      if (_isAfter(change.span, span)) break;
      pitch = change;
    }
    return pitch;
  }

  /// The subset of [sections] a selector-honouring renderer should
  /// output: every section except those suppressed by an inactive
  /// selector.
  Iterable<Section> get activeSections =>
      sections.where((s) => !s.isSelectorSuppressed);

  /// Directives in the `x_*` custom namespace, in source order.
  Iterable<Directive> get customExtensions =>
      directives.where((d) => d.isCustomExtension);

  /// Returns a new [Song] with every chord transposed by [semitones].
  ///
  /// Letter chords are remapped through the chromatic scale; chords in
  /// other notations (Nashville, Roman) are key-agnostic and pass
  /// through unchanged. The song key in [Metadata.key] is also remapped
  /// when it points at a recognised root.
  ///
  /// When [forceCommonKeys] is `true` (mirrors the `keys.force-common`
  /// ChordPro 6.100 configuration option), roots that would produce a key
  /// signature with more than 5 accidentals are substituted with their
  /// enharmonic equivalents: `C#`→`Db`, `D#`→`Eb`, `G#`→`Ab`, `A#`→`Bb`.
  ///
  /// Every letter chord is respelled according to [accidentals], so this
  /// is a normalisation pass as well as a transposition: `transposed(0,
  /// accidentals: AccidentalPreference.flats)` respells the song in flats
  /// without changing its pitch, and `transposed(12)` respells at the
  /// same pitch class.
  ///
  /// Only the typed views are transposed: [directives] is carried over
  /// unchanged, so a `{key: G}` directive in that stream keeps its
  /// source value and can disagree with the transposed [Metadata.keys]
  /// (and `{transpose}` with [Metadata.transpose], which is reset to
  /// `0`). Read the key from [metadata], not from [directives].
  Song transposed(
    int semitones, {
    AccidentalPreference accidentals = AccidentalPreference.sharps,
    bool forceCommonKeys = false,
  }) {
    final newSections = sections
        .map(
          (s) => Section(
            kind: s.kind,
            label: s.label,
            customKind: s.customKind,
            isChorusRecall: s.isChorusRecall,
            isSelectorSuppressed: s.isSelectorSuppressed,
            attributes: s.attributes,
            span: s.span,
            lines: List.unmodifiable(
              s.lines.map(
                (line) => _transposeLine(
                  line,
                  semitones,
                  accidentals,
                  forceCommonKeys: forceCommonKeys,
                ),
              ),
            ),
          ),
        )
        .toList(growable: false);

    final newKeys = metadata.keys
        .map(
          (k) =>
              _transposeKey(
                k,
                semitones,
                accidentals,
                forceCommonKeys: forceCommonKeys,
              ) ??
              k,
        )
        .toList(growable: false);

    return Song(
      metadata: metadata.copyWith(
        keys: List.unmodifiable(newKeys),
        transpose: 0,
      ),
      directives: directives,
      sections: List.unmodifiable(newSections),
      chordDefinitions: chordDefinitions,
      formatting: formatting,
      tocSuppressed: tocSuppressed,
      titlesAlignment: titlesAlignment,
      diagrams: diagrams,
      pitchChanges: List.unmodifiable([
        for (final change in pitchChanges)
          SongPitch(
            span: change.span,
            key: _transposeKey(
              change.key,
              semitones,
              accidentals,
              forceCommonKeys: forceCommonKeys,
            ),
            capo: change.capo,
            transposition: change.transposition,
            transposeQualifier: change.transposeQualifier,
          ),
      ]),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Song &&
          other.metadata == metadata &&
          listEquals(other.sections, sections) &&
          listEquals(other.chordDefinitions, chordDefinitions) &&
          listEquals(other.directives, directives) &&
          other.formatting == formatting &&
          other.tocSuppressed == tocSuppressed &&
          other.titlesAlignment == titlesAlignment &&
          other.diagrams == diagrams &&
          listEquals(other.pitchChanges, pitchChanges);

  @override
  int get hashCode => Object.hash(
        metadata,
        Object.hashAll(sections),
        Object.hashAll(chordDefinitions),
        Object.hashAll(directives),
        formatting,
        tocSuppressed,
        titlesAlignment,
        diagrams,
        Object.hashAll(pitchChanges),
      );
}

/// Whether [change] stands after [span] in the source.
bool _isAfter(SourceSpan? change, SourceSpan span) =>
    change != null &&
    (change.line > span.line ||
        change.line == span.line && change.column > span.column);

/// Transposes a metadata key spelling.
///
/// Letter-system spellings (`G`, `Am`, `F#m7`) are remapped through the
/// chromatic scale, preserving any quality/extension suffix or the name of a
/// mode (`D dorian`). Unrecognised or non-letter spellings (e.g.
/// Nashville/Roman keys, free text) are returned verbatim so callers don't
/// lose the original value.
String? _transposeKey(
  String? key,
  int semitones,
  AccidentalPreference accidentals, {
  bool forceCommonKeys = false,
}) {
  if (key == null) return null;
  final chord = Chord.tryParse(key);
  if (chord == null) {
    final end = NoteName.readFrom(key)?.length ?? 0;
    final mode = key.substring(end);
    if (end == 0 || !_modeName.hasMatch(mode)) return key;
    final root = transposeRoot(
      key.substring(0, end),
      semitones,
      accidentals: accidentals,
      forceCommonKeys: forceCommonKeys,
    );
    return '$root$mode';
  }
  if (chord.system != ChordSystem.letter) return key;
  return chord
      .transpose(
        semitones,
        accidentals: accidentals,
        forceCommonKeys: forceCommonKeys,
      )
      .raw;
}

/// The name of a mode after the root of a key, in full or shortened.
final RegExp _modeName = RegExp(
  r'^\s*(?:ionian|dorian|phrygian|lydian|mixolydian|aeolian|locrian'
  r'|ion|dor|phr|lyd|mix|aeo|loc)$',
  caseSensitive: false,
);

Line _transposeLine(
  Line line,
  int semitones,
  AccidentalPreference accidentals, {
  bool forceCommonKeys = false,
}) {
  if (line.kind != LineKind.structured) return line;
  final newTokens = <InlineToken>[];
  for (final token in line.tokens) {
    if (token is ChordToken && token.chord != null) {
      final transposed = token.chord!.transpose(
        semitones,
        accidentals: accidentals,
        forceCommonKeys: forceCommonKeys,
      );
      newTokens.add(
        ChordToken(raw: transposed.raw, chord: transposed, span: token.span),
      );
    } else {
      newTokens.add(token);
    }
  }
  return Line(tokens: List.unmodifiable(newTokens), span: line.span);
}
