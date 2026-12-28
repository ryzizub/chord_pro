## Unreleased

### Fixed

* A space before the colon of a directive no longer puts the colon into the
  value: `{artist : Ann}` is `Ann`, not `: Ann`. `{key : G}`, `{capo : 2}`,
  `{tempo : 120}` and `{transpose : 2}` are read now instead of being reported,
  and labels, comments, fonts and `{columns : 2}` are right too. A value may
  still start with a colon: `{c: :)}`.
  Spec: <https://www.chordpro.org/chordpro/chordpro-directives/>
* A backslash in lyrics and in `Line.tokens` of a comment is no longer lost:
  `AC\DC` stays `AC\DC`. Only `\[`, `\]`, `\{`, `\}` and `\\` are escapes.

## 0.10.0

The parser is compared with ChordPro 6.111.1 area by area. A transposed song
names its chords and its key as a musician expects, `Song.resolved()` applies
each `{transpose}` from the point where it stands, and a grid has typed values
whose chords move with the song.

### Breaking

* `Chord.tryParse` returns `null` for a word that only starts like a chord, such
  as `Chorus`, `Verse`, `D.C.` or `Bis`, so `ChordToken.chord` is `null` for
  `[Chorus]`. Show `ChordToken.raw` when `chord` is `null`. A text that holds
  several chords, such as `G C`, is no longer read as its first chord either.
  Read them from the new `ChordToken.chords`.
  Spec: <https://www.chordpro.org/chordpro/chordpro-chords/>
* A chord of only a bass, such as `/B`, is now a `Chord` with an empty `root`.
  Check `Chord.isRootless` before you use `Chord.root`.
* `Chord.root` may hold a longer note name than one letter and one accidental:
  `Es`, `Bes`, `F##`. `[Es]` was the chord `E` with the extension `s`.
* A lower case root stays in lower case in `Chord.transpose` and
  `transposeRoot`: `f` up two semitones is `g`, not `G`.
* `Song.transposed` names the chords and the key as a musician expects them in
  the new key: C to F turns `Eb` into `Ab` and `E/G#` into `A/C#`. A song
  without a `{key}` gets sharps on the way up and flats on the way down, and so
  do `Chord.transpose` and `transposeRoot`. Pass
  `accidentals: AccidentalPreference.sharps`, which is no longer the default,
  to get sharps everywhere as before.
  Spec: <https://www.chordpro.org/chordpro/keys_and_transpositions/>
* A transposition by 0 or by full octaves changes no name unless you pass
  `accidentals` or `forceCommonKeys`. It used to write everything in sharps.
* `forceCommonKeys` only acts on the key, and the chords follow the key. It no
  longer turns the `C#m` of a song in E into `Dbm`. On a single chord it needs
  the new `key` argument.
* `Song.transposed` keeps `Metadata.transpose`. It used to reset it to 0 while
  the `{transpose}` of the song still applied.
* `Line.tokens` of a comment line has its text, chords and annotations. It used
  to be empty. Check `Line.kind`, and not whether there are tokens, to tell a
  lyric line from a comment.
* `DiagnosticCode` has the new values `invalidKey` and `unknownChord`. Add a
  case for each to any exhaustive `switch`. A song with a bracket that is no
  chord, such as `[Chorus]`, now has a diagnostic.
* A line that starts with `{` and ends with `}` is now one directive, up to
  its last `}`. `{c: a}{c: b}` was two inline directives and is now one
  comment, `a}{c: b`. Put each directive on its own line.
  Spec: <https://www.chordpro.org/chordpro/chordpro-introduction/>
* Only a `#` in the first column starts a remark. An indented ` # text` was
  dropped and is now text, and so is an indented `#(…)` in a LilyPond body.
  Move indented remarks to the first column.
  Spec: <https://www.chordpro.org/chordpro/chordpro-introduction/>
* `{new_song}` / `{ns}` starts the next song also inside an open `tab`,
  `grid`, `abc`, `ly`, `svg`, `textblock` or `grille`. It was body text, so
  one missing `{end_of_tab}` swallowed the songs after it. To keep such a
  line as text, write a space before the name: `{ ns }` (not in a `grid`).
  Spec: <https://www.chordpro.org/chordpro/directives-new_song/>
* A `{chorus}` inside another section is ignored and the section goes on. It
  used to cut the section in two. The diagnostic
  `chorusRecallInsideSection` stays. Move the `{chorus}` after the end of
  the section.
  Spec: <https://www.chordpro.org/chordpro/directives-env_chorus/>
* A label without `label=` is the whole value. `{sov: Verse 1 of x=2}` had
  the label `Verse 1 of` and an attribute `x`. The same holds for `{chorus: …}`
  and for the shape in `{start_of_grid: …}`. To add attributes, write
  `{sov: label="Verse 1" x="2"}`.
  Spec: <https://www.chordpro.org/chordpro/directives-env/>
* A metadata value is split at `; `, so `{artist: A; B}` names two artists.
  `{title}` and `{subtitle}` stay whole, and a `{key}` takes the first value
  that names a key. Pass `metadataAutosplit: false` to `ChordPro.parse` or
  `ChordPro.parseSong` to keep the values whole.
  Spec: <https://www.chordpro.org/chordpro/chordpro-configuration-generic/>
* An attribute without a value has the value `1` and not an empty string:
  `{image: "score.png" center border}`. With `no` before it, as in
  `nocenter`, it is `0`. Compare `ImageDirective.border`, `center` and the
  `attributes` maps with `1` where you compared them with `''`.
  Spec: <https://www.chordpro.org/chordpro/directives-image/>
* A `{chord}` is a line where it stands in the song, of the new kind
  `LineKind.chordDiagrams`, and no longer an entry of
  `Song.chordDefinitions`. Read it from `Line.chordDiagrams`, and add the
  case to an exhaustive `switch` over `LineKind`. `{chord}` directives that
  follow each other share one line.
  Spec: <https://www.chordpro.org/chordpro/directives-chord/>
* An invalid `{define}` or `{chord}` is reported as
  `malformedChordDefinition` and left out, for example with an unknown
  attribute, without a value, with fewer `fingers` than `frets`, or with
  attributes after a name in brackets. It used to give a wrong diagram. It
  is still in `Song.directives`.
  Spec: <https://www.chordpro.org/chordpro/directives-define/>
* `ChordDefinition.format` has no backslash before `%{…}` any more:
  `format "\%{root}"` gives `%{root}`. Remove your own unescaping.
  Spec: <https://www.chordpro.org/chordpro/directives-define/>
* A font with a size, `{textfont: sans 13}`, sets both in
  `Song.formatting`: `font` is `sans` and `size` is `13`. `font` was the
  whole value; read the size from `size`.
  Spec: <https://www.chordpro.org/chordpro/directives-props_text_legacy/>
* `{textfont}`, `{textsize}` and `{textcolour}` set the chorus too, so
  `Song.formatting` has these values for `chorus`. To give the chorus its
  own value, write `{choruscolour: …}` after `{textcolour: …}`.
  Spec: <https://www.chordpro.org/chordpro/directives-props_chorus_legacy/>
* A selector is also active when it names a metadata item that was declared
  before the directive. An empty value, `0`, `false`, `null`, `no`, `none`
  and `off` do not count. `{comment-artist: …}` after `{artist: X}` was
  hidden and is now a line, and `{start_of_verse-artist}` is no longer
  suppressed. If you use such a name for an instrument or a user, rename the
  selector.
  Spec: <https://www.chordpro.org/chordpro/chordpro-directives/>
* A line in a `{start_of_grid}` that starts with `{` and ends with `}` is a
  directive and no longer text. `{comment: twice}` is a comment line,
  `{key: D}` changes the key and `{start_of_verse}` starts a verse. Handle
  the other values of `Line.kind` in a grid section.
  Spec: <https://www.chordpro.org/chordpro/directives-env_grid/>
* The chords of a grid move with the song in `Song.transposed`. The text on
  `Line.verbatim` has the new names too: `| C . G . |` up two semitones is
  `| D . A . |`. They used to stay at their old pitch. If you move the text of
  a grid yourself, leave that out.
  Spec: <https://www.chordpro.org/chordpro/directives-env_grid/>

### New

* `Song.pitchAt(line.span)` gives the key, the capo and the transposition in
  effect at a line, as a `SongPitch`. A `{transpose}` adds to the ones before
  it and is taken back by a `{transpose}` without a value. `printedKey` and
  `soundingKey` are the `key.print` and `key.sound` of ChordPro.
  `Song.pitchChanges` lists every place where one of them changes.
  Spec: <https://www.chordpro.org/chordpro/keys_and_transpositions/>
* `Song.resolved()` returns the song as it is played: every `{transpose}` is
  applied to the chords after it, together with `semitones` of your own. With
  `decapo: true` the `{capo}` is applied too, as with `settings.decapo`. The
  letters `s` and `f` of a `{transpose}` choose sharps and flats.
  Spec: <https://www.chordpro.org/chordpro/directives-transpose/>
* `Song.recalledChorus(section)` gives the chorus that a `{chorus}` repeats, in
  a resolved song at the pitch of the recall.
  Spec: <https://www.chordpro.org/chordpro/directives-env_chorus/>
* `Chord.transpose` takes the `key` that the chord stands in and names the new
  chord by it.
* `ChordToken.chords` lists every chord of a bracket: two for `[G C]`, one for
  `[(C)]` and `[<b>C</b>]`, none for `[Chorus]`.
* A bracket that is neither a chord nor an annotation is reported as
  `DiagnosticCode.unknownChord`, once for each text in a song.
* A `{key}` that names no key (`{key: Chorus}`), or one in lower case
  (`{key: am}`), is reported as `DiagnosticCode.invalidKey`.
* `Chord.isRootless` tells a chord of only a bass (`/B`) from other chords.
* A Roman numeral may start with an accidental: `bVII`, `#IV`.
* `Line.grid` has the bar lines, voltas, cells, repeats, strum marks and
  margins of a line in a `{start_of_grid}` as typed values, and
  `parseGridLine` reads a single line. `Line.kind` is still
  `LineKind.verbatim` and `Line.verbatim` still has the text.
  Spec: <https://www.chordpro.org/chordpro/directives-env_grid/>
* A name in a cell of a grid that is no chord is reported as
  `DiagnosticCode.unknownChord`. Write `*text` for a text.
* `Section.gridShape` is the shape that applies to a grid: its own, else that
  of the preceding grid in the song, else `1+4x4+1`.
  Spec: <https://www.chordpro.org/chordpro/directives-env_grid/>
* `Metadata.albums` and `Metadata.copyrights` hold every `{album}` and
  `{copyright}`. `album` and `copyright` still hold the last one.
  Spec: <https://www.chordpro.org/chordpro/directives-album/>
* `Metadata.durationValue` decodes `{duration}`, so `268` and `4:28` are the
  same `Duration`.
  Spec: <https://www.chordpro.org/chordpro/directives-duration/>
* `metadataAutosplit` mirrors the `metadata.autosplit` configuration option.

### Fixed

* Dutch note names (`Cis`, `Es`, `Bes`, …) are read as roots, as basses and as
  the key. `Bes7` up two semitones is `C7`, not `Bs7`.
  Spec: <https://www.chordpro.org/chordpro/chordpro-chords/>
* `Cb`, `Fb`, `E#`, `B#` and double accidentals such as `F##` move with the
  other chords. They used to stay at their old pitch.
* `/B` moves with the other chords.
* Words in brackets are no longer transposed: `[Chorus]` stays `[Chorus]`
  instead of turning into `[Dhorus]`.
* A bass in lower case moves: `C/g` up two semitones is `D/a`.
* The bass is what follows the last slash, so `C6/9/G` has the bass `G`.
* `Cma7` is read as major, not as minor.
* `C6/9` keeps the whole `6/9` in `Chord.extension`, and `Co7` has the quality
  `o`.
* `Bbb5` up two semitones is `C(b5)`, not `Cb5`, which is another chord.
* Chords in a comment move with the song: `{comment: Intro [C]}`, and the same
  in `{comment_italic}`, `{comment_box}`, `{highlight}` and the short forms.
* Chords in markup or in parentheses move, and so does every chord of a bracket
  with more than one: `[<b>C</b>]`, `[(C)]`, `[C-G]`, `[Am riff]`.
  Spec: <https://www.chordpro.org/chordpro/chordpro-markup/>
* `{define: [C]}`, `{chord: [C]}` and `{image: chord="[C]"}` move with the song,
  as the brackets ask for. Without brackets they stay.
  Spec: <https://www.chordpro.org/chordpro/directives-define/>
* `%{artist}` in a lyric line stays a part of its `TextToken`. It used to be
  read as the directive `{artist}`.
  Spec: <https://www.chordpro.org/chordpro/chordpro-configuration-format-strings/>
* A key in lower case or with a mode (`am`, `D dorian`) moves with the chords.
* A directive value may contain a `}`. `{comment: a } b}`,
  `{subtitle: of %{title}}` and a `{define}` with a `format "\%{root}"` were
  read as lyrics, and the definition was lost.
  Spec: <https://www.chordpro.org/chordpro/chordpro-directives/>
* Spaces and colons before the name of a directive are ignored, so
  `{ comment: x }` is a comment and no longer a lyric line.
* A TAB character is read as one space, as ChordPro does since 5.989.
* A `{new_song}` at the start or the end of a file, or right after another
  one, no longer makes an empty song. `{ns toc=no}` at the start of a file
  now applies to the first song.
  Spec: <https://www.chordpro.org/chordpro/directives-new_song/>
* `{ns toc}` keeps the song in the table of contents, and `{ns notoc}`
  leaves it out. It was the other way round.
  Spec: <https://www.chordpro.org/chordpro/directives-new_song/>
* A `{new_song}` whose selector does not apply, such as `{ns-ukulele}`, is
  ignored.
  Spec: <https://www.chordpro.org/chordpro/chordpro-directives/>
* A comment directive without text, such as `{c:}`, no longer adds an empty
  line.
* `\n` in a label starts a new line. `label="Verse 1\nAll"` was read as
  `Verse 1nAll`.
  Spec: <https://www.chordpro.org/chordpro/directives-env/>
* `{image: "score.png"}` sets `ImageDirective.src`, and a backslash in the
  file name stays.
  Spec: <https://www.chordpro.org/chordpro/directives-image/>
* `{grid}` turns the diagrams on, like `{g}` and `{diagrams}`.
  Spec: <https://www.chordpro.org/chordpro/directives-grid_legacy/>
* A colon after the name in a `{define}` separates, so
  `{define: A5: frets …}` defines `A5` and not `A5:`.
* A `{define}` with a repeated attribute keeps the last one. The values of
  both were joined into one list.
* In a `{define}`, a backslash gives the character after it and quotes work
  inside a word too: `format "a \"b\""` is `a "b"`.
  Spec: <https://www.chordpro.org/chordpro/directives-define/>
* A formatting directive without a value, such as `{textcolour}`, goes back
  to the previous value. `Song.formatting` kept the last colour of a song
  that had gone back to its default.
  Spec: <https://www.chordpro.org/chordpro/directives-props_text_legacy/>
* A number that is too big for an `int`, as in
  `{transpose: 99999999999999999999}` or in the shape of a grid, no longer
  throws a `FormatException`.
* The label after the shape of a grid, `{start_of_grid: 4x4 Intro}`, and a
  label without a shape, `{start_of_grid: Intro}`, are on `Section.label`.
  An empty `label=""` counts as none.
  Spec: <https://www.chordpro.org/chordpro/directives-env_grid/>
* A grid whose shape is zero, `{start_of_grid: 0}`, is reported as
  `invalidNumericValue`, and the preceding shape applies.
* `{diagrams: none}` and `{diagrams: null}` turn the diagrams off, and a
  later `{diagrams: on}` keeps the position that was given before.
  Spec: <https://www.chordpro.org/chordpro/key_value_pairs/>
* Metadata and formatting in a section that its selector hides no longer
  count in `Song.metadata` and `Song.formatting`. A `{key}` inside
  `{start_of_verse-ukulele}` changed the key for every instrument.
  Spec: <https://www.chordpro.org/chordpro/chordpro-directives/>
* A metadata directive without a value, such as `{artist:}`, adds nothing.
* `{meta: artist: A}` with a colon after the name sets the artist.
* `{key: [C]}` is the key `C`.
* An unknown `{titles}` value keeps the alignment that was set before it.

## 0.9.0

ChordPro 6.111 release. The parser is audited against ChordPro 6.111.1, whose
one file-format change is that `{columns}` now applies from the point where it
is used.

### Breaking

* Each `{columns: N}` / `{col: N}` now also produces a line in the song body, of
  the new kind `LineKind.columns`, with the count on `Line.columns`. Add a
  `LineKind.columns` case to any exhaustive `switch` over `Line.kind`. A
  `{columns}` outside a section opens a loose section, exactly as `{new_page}`
  does, so `Song.sections.first` may now be that loose section.
  Spec: <https://www.chordpro.org/chordpro/directives-columns/>

### New

* `LineKind.columns`, `Line.columns` and `Line.isColumns` give the position of
  every column change, so a song that switches layout part-way can be rendered
  correctly. `Metadata.columns` is unchanged and still holds the last value.

### Fixed

* `Metadata.other` no longer collects directives that are not metadata, such as
  `{image}`, `{comment}`, `{define}`, `{textfont}` or a labelled
  `{start_of_verse}`. They are still in `Song.directives`. Unknown directives
  and custom `{meta: name value}` items land in `other` as before.
* `{columns}` with a value that is not made of digits only, such as `-2`, is now
  reported as `DiagnosticCode.invalidNumericValue` instead of being accepted.
* `{colb}` is documented as the spec short form of `{column_break}` that it is,
  not as an extension of this parser.
  Spec: <https://www.chordpro.org/chordpro/chordpro-directives/>
* A `\u` escape is resolved only when exactly four hex digits follow it.
  `\u-041` no longer makes `ChordPro.parse` throw a `RangeError`, and
  `\u+041` no longer turns into `A`; both stay literal text.
* `{diagrams}`, `{g}`, `{no_grid}`, `{ng}` and `{titles}` now honour
  selectors: `{diagrams-ukulele: off}` only changes `Song.diagrams` when the
  `ukulele` selector is active. The directive stays in `Song.directives`.
  Spec: <https://www.chordpro.org/chordpro/chordpro-configuration-selectors/>
* `Chord.transpose` (and so `Song.transposed`) keeps a slash bass that does
  not parse as a note: `C/x` up two semitones is now `D/x` instead of `D`.
  Spec: <https://www.chordpro.org/chordpro/chordpro-chords/>
* `DiagramsSetting.toString` now shows the setting
  (`DiagramsSetting(enabled: true, position: top)`) instead of
  `Instance of 'DiagramsSetting'`.

## 0.8.0

Round-tripping release. Text that the parser used to drop on the floor —
the body of a selector-suppressed section, and a verbatim line that happens
to start with `{` — now survives into the AST, so re-emitting a song from
what was parsed no longer loses lines.

### Breaking

* A `{start_of_X-sel}` whose selector is not active now produces a `Section`
  in `Song.sections` instead of being dropped. The section is flagged with
  the new `Section.isSelectorSuppressed` and carries its body lines, so
  re-emitting a song from the AST no longer deletes the text between the
  markers ([#36](https://github.com/ryzizub/chord_pro/issues/36)).
  A renderer that honours selectors should iterate the new
  `Song.activeSections` (`sections` minus the suppressed ones) instead of
  `sections`. Two consequences of the section now being real: a run of loose
  lines interrupted by a suppressed section is split into two loose sections
  rather than joined into one, and a suppressed start inside an open section
  auto-closes it with the same `nestedSection` diagnostic an applying start
  already produced.
  Spec: <https://www.chordpro.org/chordpro/chordpro-configuration-selectors/>

### New

* `Section.isSelectorSuppressed` — `true` when the section's start directive
  carried a selector that was not active for this parse. Carried through
  `Song.transposed` and part of `Section` equality.
* `Song.activeSections` — the sections a selector-honouring renderer should
  output, i.e. `sections` without the suppressed ones.

### Fixed

* Inside a verbatim environment (`tab`, `grid`, `abc`, `ly`, `svg`,
  `textblock`, `grille`) only the matching `{end_of_X}` is interpreted now.
  A body line starting with `{` — a LilyPond `{\key c \major}`, a tab
  annotated `{riff x2}` — used to be parsed as a directive, so it vanished
  from the section body and reappeared in `Song.directives` with no
  diagnostic. Such lines are `Line.verbatim` body text again, and no longer
  land in `Song.directives`. The same rule applies to a
  selector-suppressed verbatim environment.
  Spec: <https://www.chordpro.org/chordpro/directives-env_tab/>

## 0.7.0

Correctness and API release from a full package review. Three parser bugs
fixed, value equality added across the AST, diagnostics given stable codes,
and the spec audit taught to check its own forward direction.

### Breaking

* `Diagnostic` now requires a `code`, a `DiagnosticCode` naming the condition
  it reports. Switch on `code` instead of matching `message`, which is prose
  and may be reworded in any release. Code that constructs a `Diagnostic`
  must pass one; code that only reads them is unaffected.
* `Chord.extensions` (a `List<String>` that never held more than one element)
  is now `Chord.extension`, a `String?` holding everything after the quality
  verbatim. Replace `chord.extensions.join()` with `chord.extension ?? ''`.
  The ChordPro spec defines no grammar for what follows the quality, so the
  remainder was never actually split.
  Spec: <https://www.chordpro.org/chordpro/chordpro-chords/>
* `Song.transposed` no longer returns `this` when the shift is a whole number
  of octaves. It normalises chord spelling to the requested `accidentals` as
  well as the pitch, so `transposed(0, accidentals: AccidentalPreference.flats)`
  now respells a song in flats instead of doing nothing. Callers that relied
  on `transposed(0)` being an identity should skip the call instead.
* `Chord.tryParse('b7')` and its siblings `b1`–`b7` now report
  `ChordSystem.nashville` rather than `ChordSystem.letter`. See **Fixed**.

### New

* Every public type in the AST implements `==` and `hashCode` structurally:
  `Song`, `Metadata`, `Section`, `Line`, all five `InlineToken` subtypes,
  `Chord`, `ChordDefinition`, `Directive`, `ImageDirective`, `GridAttributes`,
  `TextblockAttributes`, `DiagramsSetting`, `FormattingProps`,
  `FormattingSettings`, `Diagnostic`, `ParseResult`, `SourceSpan` and
  `RawLine`. Parsed songs can now be compared in tests, deduped, cached or
  used as map keys. The package still has zero runtime dependencies.
* `DiagnosticCode` — a stable identifier on every diagnostic, exported from
  the barrel.
* Numeric metadata directives given a non-number (`{capo: high}`,
  `{year: MCMXCIX}`, `{tempo: fast}`, `{columns: many}`, `{transpose: up}`)
  now produce a `DiagnosticCode.invalidNumericValue` warning instead of being
  dropped in silence.
* An unterminated selector-suppressed section is reported as
  `DiagnosticCode.unterminatedSuppressedSection`, matching the warning an
  unterminated ordinary section already produced.

### Fixed

* `Song.transposed` dropped `Section.attributes`, so transposing a song lost
  its grid geometry and every textblock attribute — `{start_of_grid: 4x4}`
  came back with no shape at all. The attributes are now carried over.
  Spec: <https://www.chordpro.org/chordpro/directives-env_grid/>
* A selector-suppressed section with no matching end directive swallowed the
  rest of the document, `{new_song}` included: two songs collapsed into one
  with no sections and both titles merged. Song boundaries are structural and
  are never conditional, so they now end the suppression. Nesting is tracked
  too, so a same-kind section inside a suppressed one no longer ends the
  suppression early and leaks its lines.
  Spec: <https://www.chordpro.org/chordpro/chordpro-directives/>
* Flat Nashville roots (`b1`–`b7`) were reported as `ChordSystem.letter`,
  because the notation system was re-derived from the root text, where a
  leading `b` is ambiguous between a flat and a notes-mode lowercase root.
  The system now comes from the branch that matched the root.
  Spec: <https://www.chordpro.org/chordpro/chordpro-chords/>
* `Line.tokens`, `ChordDefinition.frets` / `fingers` / `keys` and the chord
  extension list were handed out as mutable lists, so a caller could rewrite
  a parsed song in place. Every collection the parser produces is now
  unmodifiable, including the ones rebuilt by `Song.transposed`.
* A single-hex-digit brace escape on a line of its own (`\u{7}`) was left
  unresolved by a minimum-length guard, and the inline tokenizer then ate the
  backslash and read `{7}` as a directive. The guard is gone; lines with no
  backslash take a fast path instead, which is also cheaper than the three
  rewriting passes it replaces.
  Spec: <https://www.chordpro.org/chordpro/chordpro-introduction/>
* `altBrackets` was a whole-document string replacement, so the configured
  pair was rewritten inside directive values and verbatim bodies too — a song
  using `«»` as quotation marks in its `{title}` came back with brackets. The
  rewrite now applies to lyric lines only.
  Spec: <https://www.chordpro.org/chordpro/chordpro-configuration-generic/>
* A `{chorus}` recall inside an open section was appended to `Song.sections`
  *before* the section it appeared inside, losing source order. The open
  section is now closed first (reported as
  `DiagnosticCode.chorusRecallInsideSection`) and its own end directive is
  consumed quietly rather than reported as a stray end.
  Spec: <https://www.chordpro.org/chordpro/directives-chorus/>
* `settings.strict` scanned the raw directive stream, so `{meta: key D}`
  satisfied `Metadata.keys` yet still warned that no key was declared. It now
  reads the reduced metadata, and the warning's span points at the song that
  is missing the key instead of always at line 1.
* `{define: ""}` produced a chord definition named `""`, and `{image: ""}`
  produced nothing at all — in both cases silently, because the "malformed"
  diagnostic for each was unreachable. Both are now reported.

### Internal

* `test/spec_coverage_test.dart` gained the *checklist → audit* direction:
  every checklist subsection holding ticked spec obligations must be named by
  an `[§…]` coordinate in `test/spec_audit_test.dart`. Backfilled the
  subsections it found bare (§2.12, §6.7, §13.1–§13.4, §13.7, §13.8).
* The `{start_of_grid}` body-token vocabulary is unticked in
  `chordpro-spec-checklist.md` and recorded in `doc/reference/limitations.md`:
  grid bodies are captured verbatim, so those tokens were never surfaced.
* Added `test/fuzz_test.dart`, a seeded property test asserting that parsing
  is total — random input never throws and always yields at least one song —
  across the plain, option-laden and transposing paths.

---

## 0.6.3

Maintenance release: documents the `{colb}` shorthand, adds a
reverse-direction spec-coverage guard to the test suite, and widens the
`very_good_analysis` dev-dependency constraint to `<12.0.0`. No parser or
public API changes.

### Fixed

* `{colb}` — the parser's non-spec shorthand for `{column_break}` — is now
  listed in the non-spec extensions table
  (`doc/reference/non-spec-extensions.md`). The spec's own shorthand `{cb}`
  is already taken by `{comment_box}`, so `{colb}` provides an unambiguous
  short form. It was recognised by the assembler but undocumented; a new
  `test/spec_coverage_test.dart` guard now fails when any name in the
  parser's dispatch tables is absent from both the spec checklist and that
  table.
  Spec: <https://www.chordpro.org/chordpro/directives-column_break/>

---

## 0.6.2

### Breaking

* `InlineToken` is a `sealed class`. Adding `ChordRecallToken` to its
  hierarchy is a breaking change for any code with an exhaustive `switch`
  on `InlineToken` subtypes. Add a `ChordRecallToken` case (or a wildcard
  `_` fallback) to fix.

### New

* `ChordRecallToken` — new `InlineToken` subtype emitted when the tokenizer
  encounters `[^]`, the chord-recall operator introduced in ChordPro 6.070
  (experimental). Renderers should advance the active chord-change set (`cc`)
  cursor when they encounter this token.
  Spec: <https://www.chordpro.org/chordpro/ChordChanges/>
* `notesMode` parameter on `Chord.tryParse`, `tokenizeInline`, `assemble`,
  `ChordPro.parse`, and `ChordPro.parseSong` — when `true`, lowercase `a`–`g`
  are accepted as letter-system chord roots, mirroring the `settings.notes`
  ChordPro configuration option. Defaults to `false`; no behaviour change for
  existing call sites. Transposition of notes-mode roots is supported through
  the same chromatic table as uppercase roots.
* `strict` parameter on `ChordPro.parse` and `ChordPro.parseSong` (and the
  internal `assemble`) — when `true`, a `DiagnosticSeverity.warning` is
  emitted for each song that lacks a `{key}` directive, mirroring the
  `settings.strict` ChordPro configuration option. Defaults to `false`,
  consistent with the ChordPro 6.100 change that made forgiving the built-in
  default.
* `forceCommonKeys` parameter on `Song.transposed`, `Chord.transpose`, and
  `transposeRoot` — when `true`, roots that would produce key signatures with
  more than 5 accidentals are substituted with their enharmonic equivalents:
  `C#`→`Db`, `D#`→`Eb`, `G#`→`Ab`, `A#`→`Bb`. Mirrors the `keys.force-common`
  ChordPro 6.100 configuration option. Defaults to `false`; no behaviour change
  for existing call sites.
* `Preprocessor` typedef (`String Function(String line)`) exported from
  `package:chord_pro/chord_pro.dart`. Pass a list of preprocessors to
  `ChordPro.parse` / `ChordPro.parseSong` via the `preprocessors:` named
  argument; each function is applied to every physical source line in list
  order before scanning begins. Line endings (`\r\n`, `\r`) are normalised
  to `\n` before preprocessing.

---

## 0.6.1

Maintenance release: adds the `grille` delegated environment and corrects
the legacy `{no_grid}` / `{ng}` directives. No breaking changes.

### New

* `SectionKind.grille` — recognises `{start_of_grille}` / `{end_of_grille}` as
  the experimental `Grille.pm` delegated environment from the reference
  implementation. Previously these fell through to `SectionKind.custom`
  (non-verbatim); they are now captured verbatim, consistent with other
  delegated environments (`abc`, `ly`, `svg`, `textblock`).
  Spec: <https://www.chordpro.org/chordpro/directives-env_grille/>

### Fixed

* Legacy `{no_grid}` / `{ng}` now disable chord diagrams (equivalent to
  `{diagrams: off}`), matching their `{diagrams}` / `{g}` counterparts.
  Previously they fell through to the generic directive path, leaving
  `Song.diagrams` unset. Both forms remain in the lossless
  `Song.directives` stream.

---

## 0.6.0

Final ChordPro 6 spec-parity pass: fills the parser-implementable gaps
left by 0.5.0's audit. Surface changes are mostly additive; a handful of
multi-valued metadata fields move from scalar to list to match the spec.

### Breaking

* `Metadata.sortTitle` / `Metadata.sortArtist` → `Metadata.sortTitles` /
  `Metadata.sortArtists` (lists). One sort entry per `title` / `artist`
  in matching source order per `directives-sorttitle/` and
  `directives-sortartist/`. The old scalar names remain as convenience
  getters returning the first entry.
* `Metadata.key` / `Metadata.time` / `Metadata.tempo` →
  `Metadata.keys` / `Metadata.times` / `Metadata.tempos` (lists). Each
  declaration applies from its position onward per `directives-key/`,
  `directives-time/`, `directives-tempo/`. The scalar names remain as
  convenience getters for the first (primary) declaration.

### New

* `ChordPro.parse` / `parseSong` accept an `altBrackets` argument that
  rewrites a configured two-character pair (e.g. `«»`) to `[` / `]`
  before parsing. Mirrors the `parser.altbrackets` configuration option.
* `GridAttributes.ccName` and `.ccProgression` decode the ChordPro 6.070
  `cc="Name"` / `cc="Name:C1 C2 …"` forms into a typed name plus chord
  list. The raw `cc` string is still surfaced verbatim.
* `ImageDirective` accepts `trbl=` as a synonym for `bordertrbl=`
  (both names appear in the official docs).
* `{define}` / `{chord}` accept `base_fret` (underscore) as a synonym
  for `base-fret` per `directives-define/`.
* Falsy keyword set for `toc=`, `omit=`, … now covers the full
  `key_value_pairs/` list: `0`, `false`, `null`, `no`, `none`, `off`,
  plus the empty string.
* Reserved metadata namespace extended to cover the full
  `chordpro-configuration-format-strings/` list: `page`, `pageno`,
  `pages`, `pagerange`, `instrument`, `instrument.type`,
  `instrument.description`, `tuning`, `user`, `user.name`,
  `user.fullname`.

## 0.5.0

ChordPro 6 spec parity pass against the upstream reference parser
(`ChordPro/chordpro` head, currently 6.101). Net additive surface — no
breaking changes from 0.4.0.

### New typed accessors

* `Metadata.arrangers` (list, like `composers` and `lyricists`).
  Spec: <https://www.chordpro.org/chordpro/directives-arranger/>.
* `Metadata.transposeQualifier` (TransposeQualifier enum: `none`,
  `sharps`, `flats`, `followKey`). Captures the postfix
  `s | # | ♯ | f | b | ♭ | k` on `{transpose: N…}` per
  `Transpose.pm:114`. The `k` qualifier was added in ChordPro 6.100.
* `ImageDirective.label` (visible caption, ChordPro 6.040), `.href`
  (6.060), `.x`, `.y`, `.spread`, `.bordertrbl`, `.center`, `.chord`,
  `.type`, `.persist`, `.omit`.
* `ImageDirective.anchorEnum` (`ImageAnchor` enum: `paper`, `page`,
  `allpages`, `column`, `float`, `line`). `allpages` was added in
  ChordPro 6.080.
* `ChordDefinition.display` (5.989), `.format`, `.keys` (0.979),
  `.copy`, `.copyall`, `.diagram` (6.010), `.isTransposable` (6.100).
  Fingers may now be string letters (`A`–`M`, `O`–`W`, `Y`, `Z`) in
  addition to integers and muted markers.
* `Section.label` is now populated from `{start_of_*: label="…"}` as
  well as the legacy bare-value form. `Section.attributes` exposes
  any extra KV pairs.
* `Section.gridAttributes` (`GridAttributes` with `shape`, `cc`,
  `label` — `cc` defaults to `"grid"` per spec).
* `Section.textblockAttributes` (`TextblockAttributes` covering the
  full ChordPro 6.050 attribute set plus image-inherited fields).
* `Song.tocSuppressed` (from `{ns toc=no}`, ChordPro 6.040).
* `Song.titlesAlignment` (`TitlesAlignment.left|center|right`;
  `centre` accepted as alias).
* `Song.diagrams` (`DiagramsSetting{enabled, position}`; position
  enum `top|bottom|right|below`). The `{g}` shorthand now aliases
  `{diagrams}` per spec.

### Parser / scanner

* `+` accepted as an augmented quality marker (spec alternate for
  `aug`). `C+` now parses as `quality: '+'` rather than
  `extensions: ['+']`.
* `\u{X+}` brace-form unicode escape (1+ hex digits, surrogates
  recombined) added in ChordPro 6.060, alongside the existing
  `\uXXXX` 4-digit form.
* Empty `[]`, whitespace-only `[ ]+`, and pipe `[|]` chord brackets
  are recognised per ChordPro 6.020/6.080 emergency rules:
  whitespace-only and pipe become `AnnotationToken`s; empty `[]` is
  a zero-width placeholder (no token emitted).
* Auto-generated metadata names (`_key`, `key.print`, `key.sound`,
  `today`, `songindex`, `chordpro.version`, …) are reserved — user
  `{meta:}` cannot collide.
* `{define}` fret values now accept `-1` (ChordPro 6.060) and `N`
  (in addition to `x`/`X`/`-`).
* Bracketed `{define: [Name] …}` form parses as transposable
  (attributes discarded per spec).

### Reference

Verified against `lib/ChordPro/Song.pm` and
`lib/ChordPro/Chords/Transpose.pm` at `ChordPro/chordpro` HEAD plus
the upstream `Changes` file through 6.101 (2026-04-30).

## 0.4.0

Spec-compliance pass against the ChordPro reference parser.

* **Breaking**: the canonical negation form is now postfix `!` —
  `{name-sel!}` — matching the ChordPro spec and the reference Perl
  parser (`s/\!$//`). `Directive.toString` emits this form. The previous
  prefix `{name-!sel}` and legacy `{name+sel}` forms continue to be
  accepted on input for backward compatibility but are now flagged as
  non-spec.
* Conditional selectors now gate **all** directives, not just metadata
  and formatting. Sections with an inactive selector skip their entire
  body (lines, nested directives, and the section end), per spec
  ("selection applies to everything in the section, up to and including
  the final section end directive"). Comments, images, layout breaks,
  chorus recalls, and `{define}`/`{chord}` definitions are likewise
  suppressed when their selector polarity does not match.
* Add the spec-listed chord qualifiers `^` (alternate for `maj`), `h`
  (half-diminished), and `0` (diminished, literal zero). The
  pre-existing `ø`/`°` glyphs remain as documented non-spec extensions.
* Add ChordPro 6.01 scanner features: `\`-terminated line continuation
  (with leading whitespace stripped from the next line) and `\uXXXX`
  Unicode escapes anywhere in the source.
* Document explicitly which features are non-spec extensions of this
  parser (German `H`, unicode accidentals, `ø`/`°`, `NC`/`N.C.`/`N.C`,
  bracket-escapes, mid-lyric directives, legacy selector forms) and
  which spec features are not yet covered (`label="…"` parsing, Pango
  markup, `{define}` format strings).

## 0.3.0

* Add `selectors:` argument to `ChordPro.parse` / `parseSong` so callers
  can activate conditional directives. The same set is forwarded to
  `reduceFormatting`, which now honours selector polarity. Matching is
  case-insensitive.
* `Directive.toString` emits a postfix `!` for negative polarity instead
  of the legacy `+sel` form.
* Drop the unused `collection` dependency.

## 0.2.0

* Skip `#` file-comment lines per spec.
* Add `sortartist` and `tag` metadata fields.
* Accept spec-form `{name-!sel: …}` selector negation alongside the
  legacy `+sel` form.
* Emit `{comment}` / `{comment_italic}` (`ci`) / `{comment_box}` (`cb`)
  / `{highlight}` as `Line.comment` entries.
* Parse `{image: …}` into a typed `ImageDirective` exposed as
  `Line.image` entries.
* Add `Chord.transpose`, `Song.transposed`, and `metadata.transpose`.
* Recognise `{new_page}` / `{new_physical_page}` / `{column_break}` as
  `Line.layoutBreak` entries; capture `{columns}` / `{col}` as
  `metadata.columns`.
* Add `svg` and `textblock` verbatim section kinds.
* Reduce font/size/colour directives into `Song.formatting`
  (`FormattingSettings` keyed by target).
* Recognise `x_*` custom-extension directives via
  `Directive.isCustomExtension` and `Song.customExtensions`.
* Extend the chord parser to handle German `H`, unicode `♯`/`♭`,
  minor variants (`mi`, `-`), half-diminished `ø`, diminished `°`,
  and `NC`/`N.C.` no-chord markers.

## 0.1.0

* Initial
