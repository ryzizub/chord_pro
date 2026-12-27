import 'package:chord_pro/src/ast/diagrams_setting.dart';
import 'package:chord_pro/src/ast/formatting.dart';
import 'package:chord_pro/src/ast/line.dart';
import 'package:chord_pro/src/ast/metadata.dart';
import 'package:chord_pro/src/ast/section.dart';
import 'package:chord_pro/src/ast/song_pitch.dart';
import 'package:chord_pro/src/ast/titles_alignment.dart';
import 'package:chord_pro/src/chord/chord.dart';
import 'package:chord_pro/src/chord/chord_definition.dart';
import 'package:chord_pro/src/chord/chord_text.dart';
import 'package:chord_pro/src/chord/key_name.dart';
import 'package:chord_pro/src/chord/note_name.dart';
import 'package:chord_pro/src/directive/directive.dart';
import 'package:chord_pro/src/directive/image_directive.dart';
import 'package:chord_pro/src/inline/inline_token.dart';
import 'package:chord_pro/src/inline/inline_tokenizer.dart';
import 'package:chord_pro/src/source/raw_line.dart';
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
      chordDefinitions: List.unmodifiable(
        chordDefinitions.map((chord) => _transposeDefinition(chord, move)),
      ),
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
  Chord moveHere(Chord chord) => move(chord, line.span);
  final tokens = List<InlineToken>.unmodifiable(
    line.tokens.map((token) => _transposeToken(token, moveHere)),
  );
  switch (line.kind) {
    case LineKind.structured:
      return Line(tokens: tokens, span: line.span);
    case LineKind.comment:
      return Line.comment(
        comment: _commentWith(tokens, line),
        commentStyle: line.commentStyle!,
        tokens: tokens,
        span: line.span,
      );
    case LineKind.image:
      return Line.image(
        image: _transposeImage(line.image!, moveHere),
        span: line.span,
      );
    case LineKind.verbatim:
    case LineKind.layoutBreak:
    case LineKind.columns:
      return line;
  }
}

InlineToken _transposeToken(InlineToken token, Chord Function(Chord) move) {
  if (token is! ChordToken) return token;
  final chords = List<Chord>.unmodifiable(token.chords.map(move));
  if (listEquals(chords, token.chords)) return token;
  return ChordToken(
    raw: replaceChords(token.raw, token.chords, chords),
    chord: token.chord == null ? null : chords.single,
    chords: chords,
    span: token.span,
  );
}

/// The text of the comment [line] with the brackets of its new [tokens].
String _commentWith(List<InlineToken> tokens, Line line) {
  final text = line.comment!;
  // The spans of the tokens are places in the source, so that the places in
  // the text have to be read again.
  final brackets = tokenizeComment(RawLine(number: 0, text: text))
      .whereType<ChordToken>()
      .toList(growable: false);
  final moved = tokens.whereType<ChordToken>().toList(growable: false);
  if (brackets.length != moved.length) return text;
  final out = StringBuffer();
  var from = 0;
  for (final (index, bracket) in brackets.indexed) {
    final start = bracket.span.column;
    out
      ..write(text.substring(from, start))
      ..write(moved[index].raw);
    from = start + bracket.raw.length;
  }
  out.write(text.substring(from));
  return out.toString();
}

/// Moves the chord of an `{image: chord="[C]"}`. One without brackets is not
/// transposed (Song.pm:2139).
ImageDirective _transposeImage(
  ImageDirective image,
  Chord Function(Chord) move,
) {
  final name = _transposableName.firstMatch(image.chord ?? '')?[1];
  final chord = name == null ? null : Chord.tryParse(name);
  if (chord == null) return image;
  return imageDirectiveOf(
    Map.unmodifiable({...image.attributes, 'chord': '[${move(chord).raw}]'}),
    span: image.span,
  );
}

final RegExp _transposableName = RegExp(r'^\[(.*)\]$');

/// Moves a definition of a chord in brackets, `{define: [C]}`. Any other one
/// is not transposed (`directives-define/`).
ChordDefinition _transposeDefinition(
  ChordDefinition definition,
  _MoveChord move,
) {
  final chord =
      definition.isTransposable ? Chord.tryParse(definition.name) : null;
  if (chord == null) return definition;
  final name = move(chord, definition.span).raw;
  return ChordDefinition(
    name: name,
    raw: definition.raw.replaceFirst('[${definition.name}]', '[$name]'),
    span: definition.span,
    isTransposable: true,
  );
}
