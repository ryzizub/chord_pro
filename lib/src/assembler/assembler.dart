import 'package:chord_pro/src/assembler/pitch_recorder.dart';
import 'package:chord_pro/src/ast/diagrams_setting.dart';
import 'package:chord_pro/src/ast/formatting.dart';
import 'package:chord_pro/src/ast/grid_attributes.dart';
import 'package:chord_pro/src/ast/grid_shape.dart';
import 'package:chord_pro/src/ast/line.dart';
import 'package:chord_pro/src/ast/metadata.dart';
import 'package:chord_pro/src/ast/section.dart';
import 'package:chord_pro/src/ast/song.dart';
import 'package:chord_pro/src/ast/titles_alignment.dart';
import 'package:chord_pro/src/chord/chord_definition.dart';
import 'package:chord_pro/src/chord/key_name.dart';
import 'package:chord_pro/src/diagnostic/diagnostic.dart';
import 'package:chord_pro/src/diagnostic/parse_result.dart';
import 'package:chord_pro/src/directive/directive.dart';
import 'package:chord_pro/src/directive/directive_parser.dart';
import 'package:chord_pro/src/directive/image_directive.dart';
import 'package:chord_pro/src/directive/kv_parser.dart';
import 'package:chord_pro/src/grid/grid_line.dart';
import 'package:chord_pro/src/grid/grid_parser.dart';
import 'package:chord_pro/src/inline/inline_token.dart';
import 'package:chord_pro/src/inline/inline_tokenizer.dart';
import 'package:chord_pro/src/source/preprocessor.dart';
import 'package:chord_pro/src/source/raw_line.dart';
import 'package:chord_pro/src/source/scanner.dart';
import 'package:chord_pro/src/source/source_span.dart';
import 'package:chord_pro/src/util/falsy.dart';

/// Parses [source] into one or more [Song]s plus diagnostics.
///
/// [selectors] names the conditional selectors that should be treated as
/// active when reducing metadata and formatting directives. Matching is
/// case-insensitive; selectors are folded to lower-case to match what the
/// directive parser stores.
///
/// [notesMode] mirrors the `settings.notes` configuration option: when
/// `true`, lowercase `a`–`g` are accepted as letter-system chord roots.
///
/// [strict] mirrors the `settings.strict` ChordPro configuration option.
/// When `true`, a [DiagnosticSeverity.warning] is emitted for each song that
/// lacks a `{key}` directive. Defaults to `false`, matching the ChordPro
/// 6.100 change that flipped the built-in default from strict to forgiving.
///
/// [metadataAutosplit] mirrors the `metadata.autosplit` configuration
/// option: when `true`, a metadata value is split at `; `.
///
/// [preprocessors] is a list of [Preprocessor] functions applied to each
/// physical source line (in order) before the scanner processes it.
/// Mirrors the `parser.preprocess` ChordPro configuration option.
///
/// [altBrackets] is the already-validated two-character alternate chord
/// bracket pair (see `ChordPro.parse`). It is applied to lyric lines only,
/// so verbatim bodies and directive values keep the characters verbatim.
ParseResult assemble(
  String source, {
  Set<String> selectors = const {},
  bool notesMode = false,
  bool strict = false,
  bool metadataAutosplit = true,
  List<Preprocessor> preprocessors = const [],
  String? altBrackets,
}) {
  final activeSelectors = selectors.isEmpty
      ? const <String>{}
      : {for (final s in selectors) s.toLowerCase()};
  final lines = scan(_applyPreprocessors(source, preprocessors));
  final assembler = _Assembler(
    activeSelectors: activeSelectors,
    notesMode: notesMode,
    strict: strict,
    metadataAutosplit: metadataAutosplit,
    brackets: _AltBrackets.from(altBrackets),
  );
  lines.forEach(assembler.addLine);
  assembler.finish();
  return ParseResult(
    songs: assembler.songs,
    diagnostics: assembler.diagnostics,
  );
}

/// The single forward pass behind [assemble].
///
/// Holds the per-pass and per-song state; [addLine] dispatches each
/// [RawLine] to one method per branch, in the load-bearing order of
/// `.claude/rules/assembler.md` (ADR 0009).
class _Assembler {
  _Assembler({
    required this.activeSelectors,
    required this.notesMode,
    required this.strict,
    required this.metadataAutosplit,
    required this.brackets,
  });

  final Set<String> activeSelectors;
  final bool notesMode;
  final bool strict;
  final bool metadataAutosplit;
  final _AltBrackets? brackets;
  final diagnostics = <Diagnostic>[];
  final songs = <Song>[];

  List<Directive> directives = <Directive>[];
  // The part of [directives] that applies: its own selector does, and it
  // stands outside every section hidden by its selector, because the
  // selection "applies to _everything_ in the section"
  // (https://www.chordpro.org/chordpro/chordpro-directives/). The typed
  // views are reduced from it.
  List<Directive> visibleDirectives = <Directive>[];
  // The metadata items declared so far in the current song, for selectors.
  late DeclaredMetadata declared =
      DeclaredMetadata(autosplit: metadataAutosplit);
  List<Section> sections = <Section>[];
  List<ChordDefinition> chordDefs = <ChordDefinition>[];
  PitchRecorder pitch = PitchRecorder();
  // The brackets of the current song that were reported as no chord.
  Set<String> unknownChords = <String>{};
  // The line being added.
  RawLine current = const RawLine(number: 1, text: '');
  _OpenSection? open;
  // Set when a `start_of_X-selector(!)` directive doesn't apply for the
  // current selector set: every line until the matching `end_of_X` is
  // suppressed (still appended to the directive stream for round-trip).
  _StartKind? skipUntilEnd;
  // The suppressed section itself, collecting its body lines. They are
  // tokenized exactly as they would have been had the selector applied,
  // and the finished section is flagged `isSelectorSuppressed` so a
  // renderer can skip it while a re-emitter can still put the body back
  // (issue #36).
  _OpenSection? skipOpen;
  // Span of the `start_of_X` that opened [skipUntilEnd], for diagnostics.
  SourceSpan? skipStartSpan;
  // Nesting depth inside the suppressed section: a same-kind start
  // directive inside it must not be closed by the first inner end.
  int skipDepth = 0;
  // Set by the `{ns toc=no}` (or false/0) that starts the current song.
  bool pendingTocSuppressed = false;
  // Set by a `{titles}` directive in the current song.
  TitlesAlignment? titlesAlignment;
  // Set by `{diagrams}` (or `{g}` alias) in the current song.
  DiagramsSetting? diagrams;
  // The shape of the last grid in the current song. The next grid takes it
  // when it has none (https://www.chordpro.org/chordpro/directives-env_grid/).
  GridShape gridShape = GridShape.standard;

  void addLine(RawLine line) {
    if (line.isFileComment) return;
    current = line;

    final directive = parseDirectiveLine(line);

    if (directive != null && _isBoundaryLine(line, directive)) {
      _addSongBoundary(directive);
      return;
    }
    if (_addSuppressedLine(line, directive)) return;
    if (_addOpenVerbatimLine(line, directive)) return;

    if (directive != null) {
      _addDirective(directive);
      return;
    }

    // Non-directive line: either verbatim (inside tab/grid/abc/ly) or
    // structured lyric/chord content. Blank lines outside any open
    // section are dropped.
    if (open == null) {
      if (line.isBlank) return;
      open = _OpenSection(
        kind: SectionKind.loose,
        startSpan: line.span,
        notesMode: notesMode,
        altBrackets: brackets,
      );
    }
    open!.addLine(line);
    _checkChords(open!.lastLine);
  }

  /// Reports each name on [line] that should be a chord and is none
  /// (Song.pm:3071).
  void _checkChords(Line line) {
    final grid = line.grid;
    line.tokens.forEach(_checkToken);
    if (grid == null) return;
    grid.leftMargin.forEach(_checkToken);
    grid.tokens.whereType<GridCell>().forEach(_checkCell);
    grid.rightMargin.forEach(_checkToken);
  }

  void _checkToken(InlineToken token) {
    if (token is! ChordToken || token.chords.isNotEmpty) return;
    _reportUnknown(token.raw, token.span, asText: '[*${token.raw}]');
  }

  /// Checks the names in a [cell] of the line being added.
  void _checkCell(GridCell cell) {
    final start = cell.span.column - 1;
    final written =
        current.text.substring(start, start + cell.span.length).split('~');
    for (final (index, part) in cell.parts.indexed) {
      if (part is! GridChord || part.chords.isNotEmpty) continue;
      // `*text` is a text on purpose, as `[*text]` is in lyrics.
      if (written[index].startsWith('*')) continue;
      final name = _bracketedName.firstMatch(part.text)?[1] ?? part.text;
      _reportUnknown(name, cell.span, asText: '*$name');
    }
  }

  void _reportUnknown(String name, SourceSpan span, {required String asText}) {
    if (_expectedText.hasMatch(name) || !unknownChords.add(name)) return;
    diagnostics.add(
      Diagnostic(
        severity: DiagnosticSeverity.warning,
        code: DiagnosticCode.unknownChord,
        message: 'Unknown chord "$name". Write $asText for a text.',
        span: span,
      ),
    );
  }

  /// Ends the file. A `{new_song}` with nothing after it starts no song, so
  /// there is a last song only when something belongs to it. An empty file
  /// still has one, empty song.
  void finish() {
    if (songs.isEmpty || _hasSong) finishSong();
  }

  /// Whether anything but a song boundary belongs to the current song.
  bool get _hasSong =>
      open != null ||
      sections.isNotEmpty ||
      directives.any((d) => !_isSongBoundary(d.name));

  /// Whether [line], which holds [directive], is a song boundary.
  ///
  /// The boundary is tested before the open environment (Song.pm:477), so a
  /// tab or a grid that misses its end directive does not swallow the songs
  /// after it.
  bool _isBoundaryLine(RawLine line, Directive directive) {
    if (!_isSongBoundary(directive.name)) return false;
    final kind = skipUntilEnd?.kind ?? open?.kind;
    return !_isTextKind(kind) || !_spaceBeforeName.hasMatch(line.text);
  }

  /// Starts a new song at the boundary [directive]. "The current song, if
  /// any, is complete": with no song before it, the boundary belongs to the
  /// song it starts.
  /// Spec: https://www.chordpro.org/chordpro/directives-new_song/
  ///
  /// A boundary whose selector does not apply is ignored, because "all
  /// directives can be conditionally selected".
  /// Spec: https://www.chordpro.org/chordpro/chordpro-directives/
  void _addSongBoundary(Directive directive) {
    directives.add(directive);
    if (!_selectorApplies(directive)) return;
    if (_hasSong) finishSong();
    // The optional `toc=` attribute (ChordPro 6.040) is for the new song.
    final toc = parseKv(directive.value ?? '')['toc'];
    if (toc != null) pendingTocSuppressed = isFalsy(toc);
  }

  /// Flushes all per-song state into a [Song]. New per-song state must be
  /// reset here, or it leaks into the next `{new_song}`.
  void finishSong() {
    _closeSuppressedAtEndOfSong();
    _closeOpenAtEndOfSong();
    final metadata = reduceMetadata(
      _metadataDirectives(visibleDirectives, diagnostics),
      autosplit: metadataAutosplit,
      diagnostics: diagnostics,
    );
    // Checked against the reduced metadata rather than the raw directive
    // stream so `{meta: key D}` counts, and anchored on the song's own
    // first directive so the span points at the right song.
    if (strict && metadata.keys.isEmpty) {
      diagnostics.add(
        Diagnostic(
          severity: DiagnosticSeverity.warning,
          code: DiagnosticCode.missingKey,
          message: 'No {key} directive found (required by settings.strict).',
          span: directives.isEmpty
              ? const SourceSpan(line: 1, column: 1, length: 0)
              : directives.first.span,
        ),
      );
    }
    songs.add(
      Song(
        metadata: metadata,
        directives: List.unmodifiable(directives),
        sections: List.unmodifiable(sections),
        chordDefinitions: List.unmodifiable(chordDefs),
        formatting: reduceFormatting(visibleDirectives),
        tocSuppressed: pendingTocSuppressed,
        titlesAlignment: titlesAlignment,
        diagrams: diagrams,
        pitchChanges: List.unmodifiable(pitch.changes),
      ),
    );
    pendingTocSuppressed = false;
    titlesAlignment = null;
    diagrams = null;
    gridShape = GridShape.standard;
    directives = <Directive>[];
    visibleDirectives = <Directive>[];
    declared = DeclaredMetadata(autosplit: metadataAutosplit);
    sections = <Section>[];
    chordDefs = <ChordDefinition>[];
    pitch = PitchRecorder();
    unknownChords = <String>{};
  }

  void _closeSuppressedAtEndOfSong() {
    if (skipUntilEnd != null) {
      diagnostics.add(
        Diagnostic(
          severity: DiagnosticSeverity.warning,
          code: DiagnosticCode.unterminatedSuppressedSection,
          message: 'Unterminated selector-suppressed '
              '${skipUntilEnd!.kind.name} section; everything up to here '
              'was suppressed.',
          span:
              skipStartSpan ?? const SourceSpan(line: 1, column: 1, length: 0),
        ),
      );
      skipUntilEnd = null;
      skipStartSpan = null;
      skipDepth = 0;
    }
    if (skipOpen != null) {
      final s = skipOpen!.finish();
      if (s != null) sections.add(s);
      skipOpen = null;
    }
  }

  void _closeOpenAtEndOfSong() {
    if (open == null) return;
    if (open!.kind != SectionKind.loose) {
      diagnostics.add(
        Diagnostic(
          severity: DiagnosticSeverity.warning,
          code: DiagnosticCode.unterminatedSection,
          message: 'Unterminated ${open!.kind.name} section at end of song.',
          span: open!.startSpan,
        ),
      );
    }
    _finishOpen();
  }

  /// Finishes the open section, which must be non-null, and appends it to
  /// `sections`.
  void _finishOpen([SourceSpan? endSpan]) {
    final s = open!.finish(endSpan);
    if (s != null) sections.add(s);
    open = null;
  }

  void _closeLoose() {
    if (open != null && open!.kind == SectionKind.loose) {
      _finishOpen();
    }
  }

  /// Ends the selector-suppressed section at its matching end directive.
  void _endSuppressed(SourceSpan endSpan) {
    skipUntilEnd = null;
    skipStartSpan = null;
    final s = skipOpen?.finish(endSpan);
    if (s != null) sections.add(s);
    skipOpen = null;
  }

  /// Handles [line] when it falls inside a selector-suppressed section.
  /// Returns `false` when there is no such section.
  bool _addSuppressedLine(RawLine line, Directive? directive) {
    // Inside a selector-skipped section: consume until the matching end
    // directive arrives. Every directive is still appended to the
    // directive stream so that `Song.directives` is lossless — except in
    // a verbatim environment, where the body holds no directives to
    // begin with (see [_addSuppressedVerbatimLine]).
    final pending = skipUntilEnd;
    if (pending == null) return false;
    if (_isTextKind(pending.kind)) {
      _addSuppressedVerbatimLine(line, directive, pending);
      return true;
    }
    if (directive != null) {
      _addSuppressedDirective(directive, pending);
      return true;
    }
    // A body line of the suppressed section. Directives inside the
    // range are deliberately not turned into lines: they are already
    // in the directive stream, and re-running them here would apply
    // song-level settings the selector said to skip.
    skipOpen?.addLine(line);
    return true;
  }

  void _addSuppressedVerbatimLine(
    RawLine line,
    Directive? directive,
    _StartKind pending,
  ) {
    // A suppressed verbatim environment obeys the same rule as an open
    // one (see [_addOpenVerbatimLine]): only the matching end directive
    // is a directive, so nothing in the body reaches the directive
    // stream. Nesting cannot occur, since an inner `{start_of_X}` is body
    // text too. The body itself is still kept on the suppressed section
    // (issue #36), just as verbatim lines.
    if (directive != null && _endsVerbatim(line, directive, pending)) {
      directives.add(directive);
      _endSuppressed(directive.span);
    } else {
      skipOpen?.addLine(line);
    }
  }

  void _addSuppressedDirective(Directive directive, _StartKind pending) {
    directives.add(directive);
    if (_sameSection(_startKindOf(directive.name), pending)) {
      // Nested section of the same kind: it must be closed before the
      // suppressed one is.
      skipDepth++;
    } else if (_sameSection(_endKindOf(directive.name), pending)) {
      if (skipDepth > 0) {
        skipDepth--;
      } else {
        _endSuppressed(directive.span);
      }
    }
  }

  /// Adds [line] to an open verbatim section unless it is that section's
  /// end directive. Returns whether [line] was consumed.
  bool _addOpenVerbatimLine(RawLine line, Directive? directive) {
    // Inside a verbatim environment the body is printed as-is, so only
    // the matching `end_of_X` is interpreted; every other line — brace
    // leading or not — is body text (Song.pm:622 for tab, Song.pm:631
    // for the delegated environments, both of which test for their own
    // end directive before the generic directive branch is reached). A grid
    // comes after that branch (Song.pm:891), so directives work in it.
    final openVerbatim = open;
    if (openVerbatim == null || !_isTextKind(openVerbatim.kind)) return false;
    final kind = _StartKind(openVerbatim.kind, openVerbatim.customKind);
    if (_endsVerbatim(line, directive, kind)) return false;
    openVerbatim.addLine(line);
    return true;
  }

  void _addDirective(Directive directive) {
    // Every directive lands in the stream before any branch decides what
    // else to do with it: `Song.directives` is lossless (ADR 0004).
    directives.add(directive);
    final applies = _selectorApplies(directive);
    if (applies) {
      visibleDirectives.add(directive);
      final item = _metadataDirective(directive);
      if (item != null) declared.add(item);
    }

    if (_applySongSetting(directive, applies: applies)) return;

    // Selector gate. Per spec, "all directives can be conditionally
    // selected … selection applies to everything in the section, up to
    // and including the final section end directive."
    if (!applies) {
      _suppress(directive);
      return;
    }

    _addApplyingDirective(directive);
  }

  /// Whether the selector of [directive] applies where it stands. It names
  /// an instrument or a user, which the caller passes, or a metadata item
  /// that was declared before (Song.pm:1564, ADR 0012).
  bool _selectorApplies(Directive directive) {
    final selector = directive.selector;
    if (selector == null) return true;
    final isActive =
        activeSelectors.contains(selector) || declared.isTrue(selector);
    // A selector is only ever recorded together with a positive or negative
    // polarity (see `_parseInner` in directive_parser.dart), so there is no
    // `Polarity.none` case to handle here.
    return directive.polarity == Polarity.negative ? !isActive : isActive;
  }

  /// Applies a song-level setting directive. Returns whether [directive]
  /// was one, whether or not its selector [applies].
  bool _applySongSetting(Directive directive, {required bool applies}) {
    final name = directive.name;
    // Settings are conditional like every other directive: "all
    // directives can be conditionally selected"
    // (https://www.chordpro.org/chordpro/chordpro-directives/).
    // A suppressed setting is still consumed here, and it already sits in
    // the directive stream.

    // Title-block alignment hint (legacy `{titles}` directive,
    // Song.pm:2204).
    if (name == 'titles' && directive.value != null) {
      // An unknown value changes nothing (Song.pm:2373).
      final alignment = parseTitlesAlignment(directive.value!);
      if (applies && alignment != null) titlesAlignment = alignment;
      return true;
    }

    // Diagrams setting. `{grid}` and its short form `{g}` are obsolete
    // names of `{diagrams}`
    // (https://www.chordpro.org/chordpro/directives-grid_legacy/).
    if (name == 'diagrams' || name == 'grid' || name == 'g') {
      if (applies) _setDiagrams(DiagramsSetting.fromValue(directive.value));
      return true;
    }

    // Legacy `{no_grid}` / `{ng}` — obsolete since 6.020 but still
    // accepted; equivalent to `{diagrams: off}` (Song.pm:1339).
    if (name == 'no_grid' || name == 'ng') {
      if (applies) _setDiagrams(const DiagramsSetting(enabled: false));
      return true;
    }
    return false;
  }

  /// Applies [setting]. A setting without a position keeps the position
  /// that an earlier directive gave (Song.pm:2410).
  void _setDiagrams(DiagramsSetting setting) {
    diagrams = DiagramsSetting(
      enabled: setting.enabled,
      position: setting.position ?? diagrams?.position,
    );
  }

  /// Handles a directive whose selector does not apply.
  void _suppress(Directive directive) {
    // Non-section directives are simply suppressed; metadata and
    // formatting reducers already filter selector-tagged directives
    // independently from the directive stream.
    final startKind = _startKindOf(directive.name);
    if (startKind == null) return;
    skipUntilEnd = startKind;
    skipStartSpan = directive.span;
    skipDepth = 0;
    // The body is captured rather than dropped, so the suppressed
    // section is opened exactly as an applying one would be — same
    // auto-close of an enclosing section, same attribute parsing,
    // same tokenization — and only the flag differs.
    skipOpen = _startSection(startKind, directive, isSelectorSuppressed: true);
  }

  void _addApplyingDirective(Directive directive) {
    final name = directive.name;

    // Chord definitions.
    if (name == 'define') {
      _addChordDefinition(directive);
      return;
    }

    // `{chord}` "only displays the chord immediately in the song where the
    // directive occurs"
    // (https://www.chordpro.org/chordpro/directives-chord/).
    if (name == 'chord') {
      _addChordDiagram(directive);
      return;
    }

    // Chorus recall: bare `{chorus}` (no value) and the labelled
    // forms `{chorus: Final}` / `{chorus: label="Final"}` per
    // ChordPro 6.060 (Song.pm:1755).
    if (name == 'chorus') {
      _addChorusRecall(directive);
      return;
    }

    final startKind = _startKindOf(name);
    if (startKind != null) {
      open = _startSection(startKind, directive);
      return;
    }

    final commentStyle = _commentStyleOf(name);
    if (commentStyle != null) {
      // A comment without text prints nothing (Song.pm:2007).
      if ((directive.value ?? '').isEmpty) return;
      final section = _looseSection(directive.span)
        ..addCommentLine(directive, commentStyle, source: current);
      _checkChords(section.lastLine);
      return;
    }

    final layoutBreak = _layoutBreakOf(name);
    if (layoutBreak != null) {
      _looseSection(directive.span)
          .addLayoutBreak(kind: layoutBreak, span: directive.span);
      return;
    }

    // `{columns}` takes effect from the point where it is used, so it
    // needs a place in the body (`directives-columns/`, since 6.110;
    // Song.pm:2388).
    if (name == 'columns' || name == 'col') {
      _addColumns(directive);
      return;
    }

    if (name == 'image') {
      _addImage(directive);
      return;
    }

    final endKind = _endKindOf(name);
    if (endKind != null) {
      _endSection(directive, endKind);
      return;
    }

    // Other directive — not a section boundary. It already landed in
    // `directives` in [_addDirective] for metadata reduction and
    // round-tripping. `{key}`, `{capo}` and `{transpose}` also apply from
    // where they stand (`directives-key/`, `directives-transpose/`), which
    // the reduction cannot tell.
    final item = _metadataDirective(directive);
    if (item == null) return;
    pitch.add(item, autosplit: metadataAutosplit);
    if (item.name == 'key') _checkKey(item);
  }

  /// Reports a `{key}` whose first value names no key (Song.pm:2275).
  void _checkKey(Directive directive) {
    final key = splitMetadataValue(
      directive.value ?? '',
      autosplit: metadataAutosplit,
    ).firstOrNull;
    if (key == null || isKeyName(key)) return;
    diagnostics.add(
      Diagnostic(
        severity: DiagnosticSeverity.warning,
        code: DiagnosticCode.invalidKey,
        message: '{key} expects the name of a key, got "$key".',
        span: directive.span,
      ),
    );
  }

  void _addChordDefinition(Directive directive) {
    final definition = _readChordDefinition(directive);
    if (definition != null) chordDefs.add(definition);
  }

  void _addChordDiagram(Directive directive) {
    final chord = _readChordDefinition(directive);
    if (chord == null) return;
    _looseSection(directive.span).addChordDiagram(chord);
  }

  /// Reads the chord of a `{define}` or `{chord}`. Reports an invalid one
  /// and returns `null` for it, because a wrong diagram is worse than none.
  ChordDefinition? _readChordDefinition(Directive directive) {
    final value = directive.value;
    if (value == null || value.isEmpty) return null;
    final definition = parseChordDefinition(value, span: directive.span);
    if (definition == null) {
      diagnostics.add(
        Diagnostic(
          severity: DiagnosticSeverity.warning,
          code: DiagnosticCode.malformedChordDefinition,
          message: 'Malformed {${directive.name}} body.',
          span: directive.span,
        ),
      );
    }
    return definition;
  }

  void _addChorusRecall(Directive directive) {
    // Inside another section a recall is ignored, and the section goes on
    // (Song.pm:1912).
    if (open != null && open!.kind != SectionKind.loose) {
      diagnostics.add(
        Diagnostic(
          severity: DiagnosticSeverity.warning,
          code: DiagnosticCode.chorusRecallInsideSection,
          message: '{chorus} recall inside an open ${open!.kind.name} '
              'section; ignored.',
          span: directive.span,
        ),
      );
      return;
    }
    _closeLoose();
    final attrs = parseKv(directive.value ?? '', defaultKey: 'label');
    final label = _takeLabel(attrs);
    sections.add(
      Section(
        kind: SectionKind.chorus,
        lines: const [],
        span: directive.span,
        isChorusRecall: true,
        label: label,
        attributes: Map<String, String>.unmodifiable(attrs),
      ),
    );
  }

  /// Closes whatever section is open and returns a new section of
  /// [startKind] opened by [directive]. Shared by applying and
  /// selector-suppressed start directives.
  _OpenSection _startSection(
    _StartKind startKind,
    Directive directive, {
    bool isSelectorSuppressed = false,
  }) {
    if (open != null && open!.kind != SectionKind.loose) {
      diagnostics.add(
        Diagnostic(
          severity: DiagnosticSeverity.warning,
          code: DiagnosticCode.nestedSection,
          message: 'Nested or unclosed ${open!.kind.name} section; '
              'auto-closing before ${directive.name}.',
          span: directive.span,
        ),
      );
      _finishOpen();
    }
    _closeLoose();
    // Parse the start-directive body as KV attributes per spec
    // (Song.pm:1382). The bare-value form
    // `{start_of_verse: Verse 1}` is treated as `label="Verse 1"`;
    // for `start_of_grid` the legacy form `{sog: 4x4}` is treated
    // as `shape="4x4"`. An explicit `label="X"` / `shape="X"`
    // always wins.
    final defaultKey = startKind.kind == SectionKind.grid ? 'shape' : 'label';
    final attrs = parseKv(directive.value ?? '', defaultKey: defaultKey);
    var label = _takeLabel(attrs);
    GridShape? shape;
    if (startKind.kind == SectionKind.grid) {
      final grid = _takeGridShape(attrs, directive);
      // An empty label counts as none (Song.pm:1657).
      if (label == null || label.isEmpty) label = grid.label;
      shape = grid.shape;
      if (!isSelectorSuppressed) gridShape = shape;
    }
    return _OpenSection(
      kind: startKind.kind,
      customKind: startKind.customKind,
      label: label,
      attributes: Map<String, String>.unmodifiable(attrs),
      gridShape: shape,
      startSpan: directive.span,
      notesMode: notesMode,
      altBrackets: brackets,
      isSelectorSuppressed: isSelectorSuppressed,
    );
  }

  /// Reads the shape of a grid from [attrs], with the label text that may
  /// follow it: "just include the shape, optionally followed by label text"
  /// (https://www.chordpro.org/chordpro/directives-env_grid/). Text that is
  /// no shape is all label and leaves [attrs] (Song.pm:1650).
  ({GridShape shape, String? label}) _takeGridShape(
    Map<String, String> attrs,
    Directive directive,
  ) {
    final written = GridAttributes.fromAttributes(attrs);
    final measures = written.measures;
    if (measures == null) {
      return (shape: gridShape, label: _shapeLabel(attrs.remove('shape')));
    }
    final shape = GridShape(
      leftMargin: written.leftMargin ?? 0,
      measures: measures,
      beats: written.beats ?? 1,
      rightMargin: written.rightMargin ?? 0,
    );
    final label = _shapeLabel(written.shapeLabel);
    if (shape.cells > 0) return (shape: shape, label: label);
    diagnostics.add(
      Diagnostic(
        severity: DiagnosticSeverity.warning,
        code: DiagnosticCode.invalidNumericValue,
        message: 'The shape of a grid must not be zero, '
            'got "${attrs['shape']}".',
        span: directive.span,
      ),
    );
    return (shape: gridShape, label: label);
  }

  /// The open section, or a new loose one starting at [span] when none is
  /// open.
  _OpenSection _looseSection(SourceSpan span) => open ??= _OpenSection(
        kind: SectionKind.loose,
        startSpan: span,
        notesMode: notesMode,
        altBrackets: brackets,
      );

  void _addColumns(Directive directive) {
    // A malformed count is reported by [reduceMetadata], which reads the
    // same directive for `Metadata.columns`.
    final columns = parseColumnCount(directive.value ?? '');
    if (columns == null) return;
    _looseSection(directive.span)
        .addColumns(columns: columns, span: directive.span);
  }

  void _addImage(Directive directive) {
    final value = directive.value;
    if (value == null || value.isEmpty) {
      diagnostics.add(
        Diagnostic(
          severity: DiagnosticSeverity.warning,
          code: DiagnosticCode.emptyImage,
          message: 'Empty {image} directive.',
          span: directive.span,
        ),
      );
      return;
    }
    final image = parseImageDirective(value, span: directive.span);
    if (image == null) {
      diagnostics.add(
        Diagnostic(
          severity: DiagnosticSeverity.warning,
          code: DiagnosticCode.malformedImage,
          message: 'Malformed {image} directive.',
          span: directive.span,
        ),
      );
      return;
    }
    _looseSection(directive.span)
        .addImageLine(image: image, span: directive.span);
  }

  void _endSection(Directive directive, _StartKind endKind) {
    if (open == null || open!.kind == SectionKind.loose) {
      diagnostics.add(
        Diagnostic(
          severity: DiagnosticSeverity.warning,
          code: DiagnosticCode.strayEnd,
          message: 'Stray ${directive.name} without matching start.',
          span: directive.span,
        ),
      );
      return;
    }
    if (open!.kind != endKind.kind ||
        (endKind.kind == SectionKind.custom &&
            open!.customKind != endKind.customKind)) {
      diagnostics.add(
        Diagnostic(
          severity: DiagnosticSeverity.warning,
          code: DiagnosticCode.mismatchedEnd,
          message: 'Mismatched end: expected end of ${open!.kind.name}, '
              'got ${directive.name}.',
          span: directive.span,
        ),
      );
    }
    _finishOpen(directive.span);
  }
}

/// Whether [line] is the end directive of the open text environment [kind].
///
/// It has nothing before its name, so `{ eot }` is a line of the tab
/// (Song.pm:642).
bool _endsVerbatim(RawLine line, Directive? directive, _StartKind kind) {
  if (directive == null) return false;
  if (!_sameSection(_endKindOf(directive.name), kind)) return false;
  return !_spaceBeforeName.hasMatch(line.text);
}

final RegExp _spaceBeforeName = RegExp(r'^\s*\{[:\s]');

/// Removes the label from [attrs] and returns it, or `null` when there is
/// none. "The label text may contain `\n` sequences to produce multi-line
/// labels", in quotes or not.
/// Spec: https://www.chordpro.org/chordpro/directives-env/
String? _takeLabel(Map<String, String> attrs) =>
    _withNewLines(attrs.remove('label'));

/// The label in [text], which stands in the shape of a grid, or `null` when
/// nothing does.
String? _shapeLabel(String? text) {
  final trimmed = text?.trim() ?? '';
  return trimmed.isEmpty ? null : _withNewLines(trimmed);
}

String? _withNewLines(String? label) => label?.replaceAll(r'\n', '\n');

/// Whether [name] is the `{new_song}` song boundary or its `{ns}` alias.
bool _isSongBoundary(String name) => name == 'new_song' || name == 'ns';

class _StartKind {
  _StartKind(this.kind, [this.customKind]);
  final SectionKind kind;
  final String? customKind;
}

/// Whether a section of [kind] has a body that is captured verbatim, without
/// inline tokenization. In all of them but a grid, no directive is recognised
/// beyond their own `end_of_X` either, see [_isTextKind].
bool _isVerbatimKind(SectionKind kind) =>
    kind == SectionKind.tab ||
    kind == SectionKind.grid ||
    kind == SectionKind.abc ||
    kind == SectionKind.ly ||
    kind == SectionKind.svg ||
    kind == SectionKind.textblock ||
    kind == SectionKind.grille;

/// Whether a section of [kind] is a text environment: verbatim, and not a
/// grid. Such a body recognises a directive only when nothing stands before
/// its name.
bool _isTextKind(SectionKind? kind) =>
    kind != null && kind != SectionKind.grid && _isVerbatimKind(kind);

/// Whether [candidate] names the same section as [target], taking the
/// custom-environment name into account.
bool _sameSection(_StartKind? candidate, _StartKind target) =>
    candidate != null &&
    candidate.kind == target.kind &&
    (candidate.kind != SectionKind.custom ||
        candidate.customKind == target.customKind);

/// The validated alternate chord bracket pair (`parser.altbrackets`).
class _AltBrackets {
  const _AltBrackets(this.open, this.close);

  /// Returns `null` when no pair was configured.
  static _AltBrackets? from(String? pair) {
    if (pair == null) return null;
    final runes = pair.runes.toList(growable: false);
    return _AltBrackets(
      String.fromCharCode(runes[0]),
      String.fromCharCode(runes[1]),
    );
  }

  final String open;
  final String close;

  String apply(String text) =>
      text.replaceAll(open, '[').replaceAll(close, ']');
}

_StartKind? _startKindOf(String name) {
  switch (name) {
    case 'start_of_verse':
    case 'sov':
      return _StartKind(SectionKind.verse);
    case 'start_of_chorus':
    case 'soc':
      return _StartKind(SectionKind.chorus);
    case 'start_of_bridge':
    case 'sob':
      return _StartKind(SectionKind.bridge);
    case 'start_of_tab':
    case 'sot':
      return _StartKind(SectionKind.tab);
    case 'start_of_grid':
    case 'sog':
      return _StartKind(SectionKind.grid);
    case 'start_of_abc':
      return _StartKind(SectionKind.abc);
    case 'start_of_ly':
      return _StartKind(SectionKind.ly);
    case 'start_of_svg':
      return _StartKind(SectionKind.svg);
    case 'start_of_textblock':
      return _StartKind(SectionKind.textblock);
    case 'start_of_grille':
      return _StartKind(SectionKind.grille);
  }
  if (name.startsWith('start_of_')) {
    return _StartKind(SectionKind.custom, name.substring('start_of_'.length));
  }
  return null;
}

LayoutBreak? _layoutBreakOf(String name) {
  switch (name) {
    case 'new_page':
    case 'np':
      return LayoutBreak.newPage;
    case 'new_physical_page':
    case 'npp':
      return LayoutBreak.newPhysicalPage;
    case 'column_break':
    case 'colb':
      return LayoutBreak.columnBreak;
  }
  return null;
}

CommentStyle? _commentStyleOf(String name) {
  switch (name) {
    case 'comment':
    case 'c':
      return CommentStyle.plain;
    case 'comment_italic':
    case 'ci':
      return CommentStyle.italic;
    case 'comment_box':
    case 'cb':
      return CommentStyle.box;
    case 'highlight':
      return CommentStyle.highlight;
  }
  return null;
}

_StartKind? _endKindOf(String name) {
  switch (name) {
    case 'end_of_verse':
    case 'eov':
      return _StartKind(SectionKind.verse);
    case 'end_of_chorus':
    case 'eoc':
      return _StartKind(SectionKind.chorus);
    case 'end_of_bridge':
    case 'eob':
      return _StartKind(SectionKind.bridge);
    case 'end_of_tab':
    case 'eot':
      return _StartKind(SectionKind.tab);
    case 'end_of_grid':
    case 'eog':
      return _StartKind(SectionKind.grid);
    case 'end_of_abc':
      return _StartKind(SectionKind.abc);
    case 'end_of_ly':
      return _StartKind(SectionKind.ly);
    case 'end_of_svg':
      return _StartKind(SectionKind.svg);
    case 'end_of_textblock':
      return _StartKind(SectionKind.textblock);
    case 'end_of_grille':
      return _StartKind(SectionKind.grille);
  }
  if (name.startsWith('end_of_')) {
    return _StartKind(SectionKind.custom, name.substring('end_of_'.length));
  }
  return null;
}

class _OpenSection {
  _OpenSection({
    required this.kind,
    required this.startSpan,
    this.customKind,
    this.label,
    this.attributes = const {},
    this.notesMode = false,
    this.altBrackets,
    this.isSelectorSuppressed = false,
    this.gridShape,
  });

  final SectionKind kind;
  final String? customKind;
  final String? label;
  final Map<String, String> attributes;
  final SourceSpan startSpan;
  final bool notesMode;
  final _AltBrackets? altBrackets;
  final bool isSelectorSuppressed;
  final GridShape? gridShape;
  final List<Line> _lines = [];

  void addLine(RawLine line) {
    _lines.add(
      _isVerbatimKind(kind)
          // Verbatim bodies are handed to a delegate untouched, so the
          // alternate bracket pair is deliberately *not* rewritten here.
          ? Line.verbatim(
              verbatim: line.text,
              span: line.span,
              grid: kind == SectionKind.grid
                  ? parseGridLine(_withBrackets(line), notesMode: notesMode)
                  : null,
            )
          : Line(
              tokens: tokenizeInline(_withBrackets(line), notesMode: notesMode),
              span: line.span,
            ),
    );
  }

  /// [line] with the alternate chord brackets as `[` and `]`.
  RawLine _withBrackets(RawLine line) {
    final brackets = altBrackets;
    if (brackets == null) return line;
    return RawLine(number: line.number, text: brackets.apply(line.text));
  }

  /// The line that was added last.
  Line get lastLine => _lines.last;

  /// Adds the comment [directive], which stands in the line [source].
  void addCommentLine(
    Directive directive,
    CommentStyle style, {
    required RawLine source,
  }) {
    final text = directive.value ?? '';
    // The value stands after the name, which may hold the same letters.
    final head = _directiveHead.matchAsPrefix(
      source.text,
      directive.span.column,
    );
    final start = source.text.indexOf(text, head!.end);
    _lines.add(
      Line.comment(
        comment: text,
        commentStyle: style,
        tokens: text.isEmpty
            ? const []
            : tokenizeComment(
                source,
                start: start,
                end: start + text.length,
                notesMode: notesMode,
              ),
        span: directive.span,
      ),
    );
  }

  void addImageLine({
    required ImageDirective image,
    required SourceSpan span,
  }) {
    _lines.add(Line.image(image: image, span: span));
  }

  void addLayoutBreak({
    required LayoutBreak kind,
    required SourceSpan span,
  }) {
    _lines.add(Line.layoutBreak(layoutBreak: kind, span: span));
  }

  void addColumns({required int columns, required SourceSpan span}) {
    _lines.add(Line.columns(columns: columns, span: span));
  }

  /// Adds the diagram of [chord] to the line of diagrams that the directive
  /// before it made, or to a new one (Song.pm:2855).
  void addChordDiagram(ChordDefinition chord) {
    final previous = _lines.isEmpty ? null : _lines.last;
    final isOpen = previous != null && previous.isChordDiagrams;
    if (isOpen) _lines.removeLast();
    _lines.add(
      Line.chordDiagrams(
        chordDiagrams: List.unmodifiable([
          if (isOpen) ...previous.chordDiagrams,
          chord,
        ]),
        span: isOpen ? previous.span : chord.span,
      ),
    );
  }

  Section? finish([SourceSpan? endSpan]) {
    if (kind == SectionKind.loose && _lines.isEmpty) return null;
    final end = endSpan ?? (_lines.isNotEmpty ? _lines.last.span : startSpan);
    return Section(
      kind: kind,
      label: label,
      customKind: customKind,
      attributes: attributes,
      isSelectorSuppressed: isSelectorSuppressed,
      gridShape: gridShape,
      lines: List.unmodifiable(_lines),
      span: SourceSpan(
        line: startSpan.line,
        column: startSpan.column,
        length: end.line == startSpan.line
            ? (end.column + end.length - startSpan.column)
            : startSpan.length,
      ),
    );
  }
}

/// Whether the spec defines the directive [name] as something other than
/// metadata (`chordpro-directives/`), so that its value does not belong in
/// [Metadata.other].
bool _isNonMetadata(String name) {
  switch (name) {
    case 'define':
    case 'chord':
    case 'chorus':
    case 'image':
    case 'titles':
    case 'diagrams':
    case 'g':
    case 'grid':
    case 'no_grid':
    case 'ng':
    case 'pagetype':
      return true;
  }
  return _isSongBoundary(name) ||
      _startKindOf(name) != null ||
      _endKindOf(name) != null ||
      _commentStyleOf(name) != null ||
      _layoutBreakOf(name) != null ||
      matchFormattingDirective(name) != null;
}

/// Selects the directives [reduceMetadata] should see, and reports every
/// `{meta}` that names no item.
Iterable<Directive> _metadataDirectives(
  Iterable<Directive> directives,
  List<Diagnostic> diagnostics,
) sync* {
  for (final d in directives) {
    if (d.name == 'meta' && (d.value ?? '').isEmpty) {
      diagnostics.add(
        Diagnostic(
          severity: DiagnosticSeverity.warning,
          code: DiagnosticCode.emptyMeta,
          message: 'Empty {meta} directive.',
          span: d.span,
        ),
      );
      continue;
    }
    final item = _metadataDirective(d);
    if (item != null) yield item;
  }
}

/// The metadata directive that [d] is, or `null` when it is
/// [_isNonMetadata] or a `{meta}` without an item. A `{meta: key value}`
/// becomes a synthetic `{key: value}`, so that the reducer does not need to
/// know about `meta`.
///
/// Only the metadata reduction sees the expansion: per the reference
/// implementation `{meta}` declares *metadata* items, so
/// `{meta: textfont Times}` is metadata named `textfont`, not a
/// `{textfont}` formatting directive, and [reduceFormatting] is
/// deliberately given the unexpanded stream.
Directive? _metadataDirective(Directive d) {
  if (d.name != 'meta') return _isNonMetadata(d.name) ? null : d;
  // A colon may follow the name: `{meta: artist: A}` (Song.pm:2239).
  final match = _metaItem.firstMatch(d.value ?? '');
  if (match == null) return null;
  return Directive(
    name: match.group(1)!.toLowerCase(),
    selector: d.selector,
    polarity: d.polarity,
    value: match.group(2),
    span: d.span,
    fromMeta: true,
  );
}

final RegExp _metaItem = RegExp(r'^[ :]*([^ :]+)[ :]+(.*)$');

/// Applies [preprocessors] to each physical line in [source] and rejoins
/// with `\n`. Line endings are normalised to `\n` before splitting so
/// Windows (`\r\n`) and classic Mac (`\r`) inputs are handled uniformly.
/// If [preprocessors] is empty the original [source] is returned unchanged.
String _applyPreprocessors(String source, List<Preprocessor> preprocessors) {
  if (preprocessors.isEmpty) return source;
  final normalised = source.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final lines = normalised.split('\n');
  final result = StringBuffer();
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    for (final p in preprocessors) {
      line = p(line);
    }
    if (i > 0) result.write('\n');
    result.write(line);
  }
  return result.toString();
}

/// The name and the selector of a directive after its `{`, with the colon that
/// separates them from the value. Spaces and colons may stand before them
/// (Song.pm:1519).
final RegExp _directiveHead = RegExp(r'[:\s]*[^:\s}]+(?:\s*:)?');

/// The name in a cell `[C]` of a grid.
final RegExp _bracketedName = RegExp(r'^\[(.+)\]$');

/// A bracket that is no chord on purpose: a rest (`n.c.`) or one with a
/// metadata substitution in it (`%{key}`).
final RegExp _expectedText = RegExp(r'^n\.?c\.?$|%\{', caseSensitive: false);
