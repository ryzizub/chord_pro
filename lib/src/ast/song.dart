import 'package:chord_pro/src/ast/diagrams_setting.dart';
import 'package:chord_pro/src/ast/formatting.dart';
import 'package:chord_pro/src/ast/line.dart';
import 'package:chord_pro/src/ast/metadata.dart';
import 'package:chord_pro/src/ast/section.dart';
import 'package:chord_pro/src/ast/song_pitch.dart';
import 'package:chord_pro/src/ast/titles_alignment.dart';
import 'package:chord_pro/src/ast/transpose_qualifier.dart';
import 'package:chord_pro/src/chord/chord.dart';
import 'package:chord_pro/src/chord/chord_definition.dart';
import 'package:chord_pro/src/chord/key_name.dart';
import 'package:chord_pro/src/chord/note_name.dart';
import 'package:chord_pro/src/directive/directive.dart';
import 'package:chord_pro/src/directive/image_directive.dart';
import 'package:chord_pro/src/grid/grid_line.dart';
import 'package:chord_pro/src/grid/grid_transposer.dart';
import 'package:chord_pro/src/inline/inline_token.dart';
import 'package:chord_pro/src/inline/inline_tokenizer.dart';
import 'package:chord_pro/src/inline/inline_transposer.dart';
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
  }) : _recalls = const {};

  // Copies [source] with everything that a transposition changes replaced.
  Song._moved(
    Song source, {
    required this.metadata,
    required this.sections,
    required this.chordDefinitions,
    required this.pitchChanges,
    required Map<SourceSpan, _RecalledLines> recalls,
  })  : directives = source.directives,
        formatting = source.formatting,
        tocSuppressed = source.tocSuppressed,
        titlesAlignment = source.titlesAlignment,
        diagrams = source.diagrams,
        _recalls = recalls;

  /// Structured metadata collected from the song's directives.
  final Metadata metadata;

  /// Sections in source order (loose text, verses, choruses, tabs, …).
  ///
  /// Includes sections whose start directive carried an inactive
  /// selector; those are flagged with [Section.isSelectorSuppressed] so
  /// nothing is lost for re-emission. Renderers that honour selectors
  /// should iterate [activeSections] instead.
  final List<Section> sections;

  /// Chord definitions declared via `{define}`. A `{chord}` defines nothing
  /// and is a line of its section, see [Line.chordDiagrams].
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

  /// The lines of the recalled choruses that differ from those of the chorus,
  /// by the span of the recall. Only [resolved] makes them: a recall may stand
  /// at another pitch than its chorus.
  final Map<SourceSpan, _RecalledLines> _recalls;

  /// The key, capo and transposition in effect at [span], such as the
  /// `Line.span` of a line or the `Section.span` of a chorus recall.
  ///
  /// A line sounds [SongPitch.transposition] semitones higher than its chords
  /// say, plus the frets of [SongPitch.capo], because `{transpose}` is not
  /// applied to the chords of a parsed song. [resolved] applies it.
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
  /// `{transpose}` in the song still applies on top of the new chords; use
  /// [resolved] to apply it too.
  ///
  /// Spec: <https://www.chordpro.org/chordpro/keys_and_transpositions/>
  Song transposed(
    int semitones, {
    AccidentalPreference? accidentals,
    bool forceCommonKeys = false,
  }) =>
      _move(
        _Move(
          semitones,
          accidentals: accidentals,
          forceCommonKeys: forceCommonKeys,
        ),
      );

  /// Returns a new [Song] with the chords as they are played: every
  /// `{transpose}` is applied to the chords after it, and [semitones] on top.
  ///
  /// With [decapo] the `{capo}` in effect is applied too, which gives the
  /// chords to play without a capo. Mirrors the `decapo` setting of ChordPro.
  ///
  /// The names follow the key at each line, as with [transposed]. The letter
  /// of a `{transpose: 2f}` decides whether the chords are written in sharps
  /// or in flats, while the keys keep their usual names. Without a letter and
  /// without a `{key}` the names have sharps when the sum of all
  /// transpositions is positive and flats when it is negative. [accidentals]
  /// works as in [transposed] and wins over the letter, and so does
  /// [forceCommonKeys].
  ///
  /// Nothing is left to apply in the new song: [pitchAt] gives the key as it
  /// is played and no transposition, and with [decapo] no capo. Resolving it
  /// again gives an equal song. Each of [Metadata.keys] is the key of the
  /// first chord after its `{key}`. [directives] stay as in the source.
  ///
  /// A chorus recall has no lines of its own; [recalledChorus] gives them at
  /// the pitch of the recall.
  ///
  /// Spec: <https://www.chordpro.org/chordpro/directives-transpose/>
  Song resolved({
    int semitones = 0,
    AccidentalPreference? accidentals,
    bool forceCommonKeys = false,
    bool decapo = false,
  }) =>
      _move(
        _Move(
          semitones,
          accidentals: accidentals,
          forceCommonKeys: forceCommonKeys,
          isResolving: true,
          decapo: decapo,
        ),
      );

  /// The chorus that [recall] repeats: the last one before it, with the label
  /// of the recall if it has one.
  ///
  /// In a [resolved] song the chords have the pitch of the recall, which is
  /// not that of the chorus when a `{transpose}` stands between them. In any
  /// other song they are as written.
  ///
  /// The new section has the span of [recall], and its lines keep their spans
  /// in the chorus. Returns `null` when [recall] is no chorus recall of this
  /// song, or when no chorus stands before it.
  ///
  /// Spec: <https://www.chordpro.org/chordpro/directives-env_chorus/>
  Section? recalledChorus(Section recall) {
    final chorus = _chorusBefore(recall, sections);
    if (chorus == null) return null;
    return Section(
      kind: chorus.kind,
      label: recall.label ?? chorus.label,
      lines: _recalls[recall.span]?.lines ?? chorus.lines,
      span: recall.span,
      attributes: chorus.attributes,
    );
  }

  Song _move(_Move move) {
    final moveChord = _chordMover(move);
    final movedSections = List<Section>.unmodifiable(
      sections.map((section) => _transposeSection(section, moveChord)),
    );
    final keys = List<String>.unmodifiable(_movedKeys(move));
    return Song._moved(
      this,
      metadata: move.isResolving
          ? metadata.resolvedWith(keys: keys, decapo: move.decapo)
          : metadata.copyWith(keys: keys),
      sections: movedSections,
      chordDefinitions: List.unmodifiable(
        chordDefinitions.map((chord) => _transposeDefinition(chord, moveChord)),
      ),
      pitchChanges: List.unmodifiable(pitchChanges.map(move.pitch)),
      recalls: Map.unmodifiable(_movedRecalls(move, movedSections)),
    );
  }

  /// Moves each chord by the pitch where it stands.
  ///
  /// The chords of a [recall] are at [recalledShift] from the chorus already.
  /// They move by the pitch at the recall instead of that at [chorusEnd].
  _MoveChord _chordMover(
    _Move move, {
    SongPitch? recall,
    SongPitch? chorusEnd,
    int recalledShift = 0,
  }) {
    final firstKey = pitchChanges
            .map((change) => change.key)
            .firstWhere((key) => key != null, orElse: () => null) ??
        metadata.key;
    final shift = recall == null || chorusEnd == null
        ? 0
        : move.semitonesAt(recall) - move.semitonesAt(chorusEnd);
    return (chord, span) {
      final here = pitchAt(span);
      final key = here.key ?? firstKey;
      return move.chord(
        chord,
        move.semitonesAt(here) + shift,
        key: key == null ? null : transposeKeyName(key, recalledShift),
        qualifier: (recall ?? here).transposeQualifier,
      );
    };
  }

  /// The lines of the recalled choruses after [move], where they differ from
  /// those of the chorus in [movedSections].
  ///
  /// A recall repeats its chorus with any `{transpose}` inside, moved by what
  /// has changed since the end of the chorus (Song.pm:1937).
  Map<SourceSpan, _RecalledLines> _movedRecalls(
    _Move move,
    List<Section> movedSections,
  ) {
    final recalls = <SourceSpan, _RecalledLines>{};
    for (final recall in sections.where((section) => section.isChorusRecall)) {
      final chorus = _chorusBefore(recall, sections);
      if (chorus == null || chorus.lines.isEmpty) continue;
      final before = _recalls[recall.span] ?? _RecalledLines(chorus.lines);
      final here = pitchAt(recall.span);
      final chorusEnd = pitchAt(_endOf(chorus));
      final moveChord = _chordMover(
        move,
        recall: here,
        chorusEnd: chorusEnd,
        recalledShift: before.shift,
      );
      final lines = List<Line>.unmodifiable(
        before.lines.map((line) => _transposeLine(line, moveChord)),
      );
      if (listEquals(lines, _chorusBefore(recall, movedSections)!.lines)) {
        continue;
      }
      recalls[recall.span] = _RecalledLines(
        lines,
        shift:
            before.shift + move.semitonesAt(here) - move.semitonesAt(chorusEnd),
      );
    }
    return recalls;
  }

  /// Where [chorus] ends: at its `{end_of_chorus}`, or at its last line when
  /// another section or the end of the song closes it.
  SourceSpan _endOf(Section chorus) {
    final last = chorus.lines.last.span;
    final next = sections
        .map((section) => section.span)
        .where((span) => _isAfter(span, last))
        .firstOrNull;
    return directives
            .where((directive) => _endOfChorus.contains(directive.name))
            .map((directive) => directive.span)
            .where((span) => _isAfter(span, last))
            .where((span) => next == null || _isAfter(next, span))
            .firstOrNull ??
        last;
  }

  /// The [Metadata.keys] after [move].
  Iterable<String> _movedKeys(_Move move) {
    final spans = {
      for (final directive in directives)
        if (_setsKey(directive)) directive.span,
    };
    final changes = pitchChanges
        .where((change) => spans.contains(change.span))
        .toList(growable: false);
    if (!move.isResolving || changes.isEmpty) {
      return metadata.keys.map((key) => move.key(key, move.semitones));
    }
    return [
      for (final (index, change) in changes.indexed)
        move
            .pitch(
              _pitchOfFirstChord(
                after: change.span!,
                before: changes.elementAtOrNull(index + 1)?.span,
              ),
            )
            .key!,
    ];
  }

  /// Where the chords of [section] stand. Those of a recalled chorus stand at
  /// the recall.
  Iterable<SourceSpan> _chordSpans(Section section) {
    if (section.isChorusRecall) {
      return [if (_chorusBefore(section, sections) != null) section.span];
    }
    return section.lines.where(_hasChord).map((line) => line.span);
  }

  /// The pitch at the first chord between a `{key}` and the next one, or the
  /// last pitch there when no chord is.
  SongPitch _pitchOfFirstChord({
    required SourceSpan after,
    required SourceSpan? before,
  }) {
    bool isBetween(SourceSpan span) =>
        !_isAfter(after, span) && (before == null || _isAfter(before, span));

    final chords = activeSections.expand(_chordSpans).where(isBetween);
    return chords.isNotEmpty
        ? pitchAt(chords.first)
        : pitchChanges.lastWhere((change) => isBetween(change.span!));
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
          listEquals(other.pitchChanges, pitchChanges) &&
          mapEquals(other._recalls, _recalls);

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
        mapHash(_recalls),
      );
}

/// Whether a chord stands on [line], in the text or in a grid.
bool _hasChord(Line line) {
  final grid = line.grid;
  final tokens = [...line.tokens, ...?grid?.leftMargin, ...?grid?.rightMargin];
  final cells = grid?.tokens.whereType<GridCell>() ?? const <GridCell>[];
  return tokens
          .whereType<ChordToken>()
          .any((token) => token.chords.isNotEmpty) ||
      cells
          .expand((cell) => cell.parts)
          .whereType<GridChord>()
          .any((part) => part.chords.isNotEmpty);
}

/// Whether [change] stands after [span] in the source.
bool _isAfter(SourceSpan? change, SourceSpan span) =>
    change != null &&
    (change.line > span.line ||
        change.line == span.line && change.column > span.column);

/// Whether [directive] is a `{key}`, which may be written `{meta: key C}`.
bool _setsKey(Directive directive) =>
    directive.name == 'key' ||
    directive.name == 'meta' && _metaKey.hasMatch(directive.value ?? '');

const _endOfChorus = {'end_of_chorus', 'eoc'};

final RegExp _metaKey = RegExp('^[ :]*key[ :]', caseSensitive: false);

/// The last chorus before [recall] in [sections].
Section? _chorusBefore(Section recall, List<Section> sections) {
  if (!recall.isChorusRecall) return null;
  Section? chorus;
  for (final section in sections) {
    if (section.isChorusRecall) {
      if (section.span == recall.span) return chorus;
    } else if (section.kind == SectionKind.chorus &&
        !section.isSelectorSuppressed) {
      chorus = section;
    }
  }
  return null;
}

/// The lines of a recalled chorus, [shift] semitones from those of the chorus.
class _RecalledLines {
  const _RecalledLines(this.lines, {this.shift = 0});

  final List<Line> lines;
  final int shift;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _RecalledLines &&
          listEquals(other.lines, lines) &&
          other.shift == shift;

  @override
  int get hashCode => Object.hash(Object.hashAll(lines), shift);
}

/// What [Song.transposed] and [Song.resolved] were asked for.
class _Move {
  const _Move(
    this.semitones, {
    required this.accidentals,
    required this.forceCommonKeys,
    this.isResolving = false,
    this.decapo = false,
  });

  final int semitones;
  final AccidentalPreference? accidentals;
  final bool forceCommonKeys;

  /// Whether to apply the `{transpose}` of the song.
  final bool isResolving;

  /// Whether to apply the `{capo}` of the song.
  final bool decapo;

  /// How far the chords at [pitch] move.
  int semitonesAt(SongPitch pitch) =>
      semitones +
      (isResolving ? pitch.transposition : 0) +
      (decapo ? pitch.capo : 0);

  Chord chord(
    Chord chord,
    int semitones, {
    required String? key,
    required TransposeQualifier qualifier,
  }) =>
      chord.transpose(
        semitones,
        key: key,
        accidentals: accidentals ?? (isResolving ? _written(qualifier) : null),
        forceCommonKeys: forceCommonKeys,
      );

  String key(String key, int semitones) => transposeKeyName(
        key,
        semitones,
        accidentals: accidentals,
        forceCommonKeys: forceCommonKeys,
      );

  SongPitch pitch(SongPitch pitch) {
    final key = pitch.key;
    return SongPitch(
      span: pitch.span,
      key: key == null ? null : this.key(key, semitonesAt(pitch)),
      capo: decapo ? 0 : pitch.capo,
      transposition: isResolving ? 0 : pitch.transposition,
      transposeQualifier:
          isResolving ? TransposeQualifier.none : pitch.transposeQualifier,
    );
  }

  static AccidentalPreference? _written(TransposeQualifier qualifier) =>
      switch (qualifier) {
        TransposeQualifier.sharps => AccidentalPreference.sharps,
        TransposeQualifier.flats => AccidentalPreference.flats,
        TransposeQualifier.followKey || TransposeQualifier.none => null,
      };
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
      gridShape: section.gridShape,
      span: section.span,
      lines: List.unmodifiable(
        section.lines.map((line) => _transposeLine(line, move)),
      ),
    );

Line _transposeLine(Line line, _MoveChord move) {
  Chord moveHere(Chord chord) => move(chord, line.span);
  final tokens = List<InlineToken>.unmodifiable(
    line.tokens.map((token) => moveChordsOf(token, moveHere)),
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
    case LineKind.chordDiagrams:
      return Line.chordDiagrams(
        chordDiagrams: List.unmodifiable(
          line.chordDiagrams.map((chord) => _transposeDefinition(chord, move)),
        ),
        span: line.span,
      );
    case LineKind.verbatim:
      final grid = line.grid;
      if (grid == null) return line;
      final moved = moveGridLine(grid, line.verbatim!, moveHere);
      return Line.verbatim(
        verbatim: moved.text,
        grid: moved.grid,
        span: line.span,
      );
    case LineKind.layoutBreak:
    case LineKind.columns:
      return line;
  }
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

/// Moves a chord in brackets, `{define: [C]}` or `{chord: [C]}`. Any other one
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
