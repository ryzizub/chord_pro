import 'package:chord_pro/src/ast/diagrams_setting.dart';
import 'package:chord_pro/src/ast/formatting.dart';
import 'package:chord_pro/src/ast/line.dart';
import 'package:chord_pro/src/ast/metadata.dart';
import 'package:chord_pro/src/ast/section.dart';
import 'package:chord_pro/src/ast/song_pitch.dart';
import 'package:chord_pro/src/ast/titles_alignment.dart';
import 'package:chord_pro/src/chord/chord.dart';
import 'package:chord_pro/src/chord/chord_definition.dart';
import 'package:chord_pro/src/chord/key_name.dart';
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
  /// through unchanged. Every key is also remapped when it can be read. With
  /// no semitones and no other argument the song stays equal.
  ///
  /// The new names are those that a musician expects in the new key: C to G
  /// turns `Eb` into `Bb`, not into `A#`. The new key itself has the name with
  /// fewer accidentals. Each `{key}` counts from its line on, and the first
  /// one also for the lines before it. In a song without a `{key}` the names
  /// have sharps when [semitones] is positive and flats when it is negative.
  ///
  /// With [accidentals] every key, root and bass is written in sharps or in
  /// flats, so `transposed(0, accidentals: AccidentalPreference.flats)`
  /// respells the song in flats without changing its pitch.
  ///
  /// When [forceCommonKeys] is `true` (mirrors the `keys.force-common`
  /// ChordPro 6.100 configuration option), a key with more than six
  /// accidentals is replaced by its common name, and the chords follow it:
  /// `transposed(0, forceCommonKeys: true)` writes a song in D sharp as one in
  /// E flat.
  ///
  /// Only the typed views are transposed: [directives] is carried over
  /// unchanged, so a `{key: G}` directive in that stream keeps its
  /// source value and can disagree with the transposed [Metadata.keys].
  /// Read the key from [metadata] or [pitchAt], not from [directives]. A
  /// `{transpose}` in the song still applies on top of the new chords.
  ///
  /// Spec: <https://www.chordpro.org/chordpro/keys_and_transpositions/>
  Song transposed(
    int semitones, {
    AccidentalPreference? accidentals,
    bool forceCommonKeys = false,
  }) {
    final firstKey = pitchChanges
            .map((change) => change.key)
            .firstWhere((key) => key != null, orElse: () => null) ??
        metadata.key;
    Chord move(Chord chord, SourceSpan span) => chord.transpose(
          semitones,
          accidentals: accidentals,
          forceCommonKeys: forceCommonKeys,
          key: pitchAt(span).key ?? firstKey,
        );
    String moveKey(String key) => transposeKeyName(
          key,
          semitones,
          accidentals: accidentals,
          forceCommonKeys: forceCommonKeys,
        );

    return Song(
      metadata: metadata.copyWith(
        keys: List.unmodifiable(metadata.keys.map(moveKey)),
      ),
      directives: directives,
      sections: List.unmodifiable(
        sections.map((section) => _transposeSection(section, move)),
      ),
      chordDefinitions: chordDefinitions,
      formatting: formatting,
      tocSuppressed: tocSuppressed,
      titlesAlignment: titlesAlignment,
      diagrams: diagrams,
      pitchChanges: List.unmodifiable(
        pitchChanges.map((change) => _transposePitch(change, moveKey)),
      ),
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

SongPitch _transposePitch(
  SongPitch pitch,
  String Function(String key) moveKey,
) {
  final key = pitch.key;
  return SongPitch(
    span: pitch.span,
    key: key == null ? null : moveKey(key),
    capo: pitch.capo,
    transposition: pitch.transposition,
    transposeQualifier: pitch.transposeQualifier,
  );
}

/// Gives the new chord for one that stands at a span.
typedef _MoveChord = Chord Function(Chord chord, SourceSpan span);

Section _transposeSection(Section section, _MoveChord move) => Section(
      kind: section.kind,
      label: section.label,
      customKind: section.customKind,
      isChorusRecall: section.isChorusRecall,
      isSelectorSuppressed: section.isSelectorSuppressed,
      attributes: section.attributes,
      span: section.span,
      lines: List.unmodifiable(
        section.lines.map((line) => _transposeLine(line, move)),
      ),
    );

Line _transposeLine(Line line, _MoveChord move) {
  if (line.kind != LineKind.structured) return line;
  return Line(
    tokens: List.unmodifiable(
      line.tokens.map((token) => _transposeToken(token, line.span, move)),
    ),
    span: line.span,
  );
}

InlineToken _transposeToken(
  InlineToken token,
  SourceSpan line,
  _MoveChord move,
) {
  final chord = token is ChordToken ? token.chord : null;
  if (chord == null) return token;
  final moved = move(chord, line);
  return ChordToken(raw: moved.raw, chord: moved, span: token.span);
}
