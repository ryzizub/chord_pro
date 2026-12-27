# Format audit for 0.10.0

Status: agreed on 2026-12-27, option a) for every decision. The five checklist
corrections are agreed too.

## What was compared

- The library at `21b48d7`: 573 tests pass, 5 are skipped as `AUDIT:`.
- The reference program ChordPro 6.111.1 and its pages.
- 6.111.1 (2026-12-15) is still the newest release on the release notes page.

Every difference below was run on both sides with a small song written for
this audit. Pages are named after their files on chordpro.org. `Song.pm:N` is
a line of the reference program.

Severity:

- **High**: text, a definition or a song is lost or wrong for input the pages
  document.
- **Medium**: a typed value is wrong or missing, the source text survives.
- **Low**: rare or malformed input.

## Differences

### A. Directive lines

| # | Input | Library | Format | Source | Severity |
|---|---|---|---|---|---|
| A1 | `{c: a } b}` | a lyric line with a cut directive in it | one comment, `a } b` | ChordPro-Introduction ("lines that start with `{` and end with `}`"), Song.pm:770 | High |
| A1 | `{define: X frets 0 0 0 0 0 0 format "%{root}y"}` | the definition is lost, its text becomes a lyric line | a definition | Directives-define, Song.pm:770 | High |
| A1 | `{subtitle: of %{title}}` | a lyric line | a subtitle | Song.pm:770 | High |
| A2 | `{ c : x }`, `{:c: x}` | a lyric line | a comment | Song.pm:1519 | Low |
| A3 | ` # text` (space before `#`), also in `ly`, `tab`, `abc` | the line is dropped | text; only a `#` in the first column is a remark | ChordPro-Introduction, Song.pm:497 | High |
| A4 | a TAB character | kept | one space | release notes 5.989, Song.pm:434 | Low |

### B. Labels and attributes

| # | Input | Library | Format | Source | Severity |
|---|---|---|---|---|---|
| B1 | `{sov: label="Verse 1\nAll"}` | `Verse 1nAll` | two lines | Directives-env, Utils.pm:145 | High |
| B2 | `{sov: Verse 1 of x=2}` | label `Verse 1 of`, attribute `x` | the whole text is the label | Directives-env, Utils.pm:119 | Low |
| B3 | `{image: "score.png"}` | `src` is null, the name is an attribute key | the file name | Directives-image (first example) | High |
| B3 | `{image: "my pic.png" width=100}` | the name is torn into two keys | `my pic.png` | Directives-image | High |
| B4 | `{no_grid}` then `{grid}` | diagrams stay off | diagrams on | Directives-grid_legacy | Medium |
| B5 | `{diagrams: none}`, `{diagrams: null}` | on | off | Key_Value_Pairs | Medium |
| B6 | `{titles: center}` then `{titles: middle}` | the setting is lost | `center` stays | Song.pm:2370 | Low |

### C. Songs and sections

| # | Input | Library | Format | Source | Severity |
|---|---|---|---|---|---|
| C1 | `{ns}` while a tab, a grid or `abc` is open | body text; the rest of the file is swallowed | the next song starts | Song.pm:477 | High |
| C2 | `{ns}` at the start or the end of a file | an extra empty song | no extra song | Directives-new_song ("the current song, if any") | High |
| C3 | `{ns-ukulele}` for a guitar | a new song | ignored | ChordPro-Directives, conditional directives | Medium |
| C4 | `{chorus}` inside an open verse | the verse is cut in two | the recall is ignored, the verse goes on | Song.pm:1908 | Medium |
| C5 | `{c:}` | an empty comment line | nothing | Song.pm:2001 | Low |

### D. Metadata

| # | Input | Library | Format | Source | Severity |
|---|---|---|---|---|---|
| D1 | `{artist: A; B}` | one artist `A; B` | two artists | ChordPro-Configuration-Generic (`autosplit`, on by default), Song.pm:2242 | High |
| D2 | two `{album}` | only the last | both | Directives-album | Medium |
| D2 | two `{copyright}` | only the last | both | ChordPro-Configuration-Format-Strings ("All metadata items can have multiple values") | Medium |
| D3 | `{duration: 268}` | the text `268` | the same as `4:28` | Directives-duration | Medium |
| D4 | `{meta: artist: C}` | an unknown item `artist:` | the artist | Song.pm:2239 | Low |
| D5 | `{artist:}` | an empty artist | nothing | Song.pm:2239 | Low |
| D6 | `{key: [C]}` | `[C]` | `C` | Song.pm:2260 | Low |
| D7 | `{key: D}` inside a section hidden by its selector | counts in `Song.metadata` | does not count | ChordPro-Directives ("selection applies to _everything_ in the section") | Medium |

`{title}` and `{subtitle}` are not split at `; `. The reference does the same.

### E. `{define}` and `{chord}`

| # | Input | Library | Format | Source | Severity |
|---|---|---|---|---|---|
| E1 | `{chord: Am}` | an entry in `Song.chordDefinitions`, no place in the song | a diagram at that place | Directives-chord ("only displays the chord immediately in the song where the directive occurs") | High |
| E2 | `{define: A frets 0 0 0 0 0 0 nonsense}` | a seventh, muted string | rejected with a warning | Song.pm:2768 | Medium |
| E2 | six frets with two fingers | accepted | rejected with a warning | Song.pm:2732 | Medium |
| E2 | `{define: [C] frets 0 0 0 0 0 0}` | the frets vanish without a word | a warning | Directives-define, Song.pm:2781 | Medium |
| E3 | `{define: A5: frets …}` | the name is `A5:` | `A5` | reference run | Low |
| E4 | `format "a \"b\" c"` | the backslashes stay | `a "b" c` | reference run | Low |

### F. Formatting

| # | Input | Library | Format | Source | Severity |
|---|---|---|---|---|---|
| F1 | `{chordcolour: green}` then `{chordcolour}` | stays green | back to the previous value | Directives-props_text_legacy, Directives-props_chord_legacy | Medium |
| F2 | `{textfont: sans 13}` | the size is not set | sets font and size | Directives-props_text_legacy | Medium |
| F3 | `{choruscolour: red}` then `{textcolour: blue}` | the chorus stays red | the chorus is blue too | Directives-props_chorus_legacy | Medium |

### G. Selectors

| # | Input | Library | Format | Source | Severity |
|---|---|---|---|---|---|
| G1 | `{artist: X}` then `{c-artist: …}` or `{sov-artist}` | hidden | shown: the last thing a selector is tried as is a metadata item | ChordPro-Directives, conditional directives | Medium |

### H. Grids

| # | Input | Library | Format | Source | Severity |
|---|---|---|---|---|---|
| H1 | any grid line | plain text | cells, bars, voltas, repeats, strums, margins | Directives-env_grid | High |
| H2 | +2 on <code>&#124; C . G . &#124;</code> | unchanged | <code>&#124; D . A . &#124;</code>, also in `C~G`, strum lines and margins | Directives-env_grid ("The chords are subject to transposition") | High |
| H3 | `{c: twice}`, `{key: D}` inside a grid | grid text | they work as directives | Song.pm:770 comes before the grid branch at :891 | Medium |
| H4 | `{sog}` without a shape | no values | the shape of the preceding grid, else `1+4x4+1` | Directives-env_grid | Medium |
| H5 | `{sog: 4x4 Intro}`, `{sog: Intro}` | no label | the label `Intro` | Directives-env_grid, Song.pm:1624-1655 | Medium |

## Decisions

Each one has a recommendation. "Break" means a CHANGELOG entry under
`### Breaking`.

1. **How a grid line is typed.**
   a) `Line.grid` holds a `GridLine` next to the present `Line.verbatim`;
   `Line.kind` stays `verbatim`.
   b) A new `LineKind.grid`.
   Recommended: a. It adds and breaks nothing.
2. **Directives inside a grid (H3).**
   a) They work, as in the reference. Break: 0.8.0 made them text.
   b) They stay text.
   Recommended: a.
3. **`{ns}` in an open tab, grid or `abc` (C1).**
   a) It ends the song, with the present diagnostic for the open section.
   b) It stays text.
   Recommended: a. One missing `{eot}` loses the rest of a songbook today.
4. **`{chorus}` inside an open section (C4).**
   a) Ignored with the present diagnostic, the section stays whole.
   b) The section is closed, as today.
   Recommended: a. The directive stays in `Song.directives`.
5. **The place of `{chord}` (E1).**
   a) A new `LineKind.chordDiagrams`; `{chord}` leaves
   `Song.chordDefinitions`, because it does not define anything for the song.
   Break: add a case to an exhaustive `switch`.
   b) The same line, but the entry also stays in `chordDefinitions`.
   Recommended: a.
6. **`{artist: A; B}` (D1).**
   a) Split by default, with a `metadataAutosplit` parameter to turn it off.
   Break: the lists get more entries.
   b) Off by default.
   Recommended: a. It is the default of the format.
7. **More than one album or copyright (D2), and the duration (D3).**
   a) Add `albums`, `copyrights` and `durationValue` (a `Duration?`); `album`,
   `copyright` and `duration` stay as they are.
   b) Change the types of the present fields.
   Recommended: a.
8. **An invalid `{define}` (E2).**
   a) It is left out of `chordDefinitions` and reported as a new diagnostic.
   Break.
   b) It is kept as today and reported.
   Recommended: a. A wrong diagram is worse than none.
9. **Two directives on one line, `{c: a}{c: b}` (A1).**
   a) One directive up to the last `}`, as in the format. Break.
   b) Keep the extension that reads two.
   Recommended: a. The two rules cannot both hold. `text {c: a} text` stays
   an extension.
10. **Selectors that name a metadata item (G1).**
    a) Implement, evaluated at the place of the directive.
    b) Document as a limit.
    Recommended: a. The checklist already counts it as done.
11. **TAB to space (A4).**
    a) Follow the reference. Columns in spans do not move.
    b) Keep the TAB and document it.
    Recommended: a.

All other differences have one possible fix and are fixed as the table says.

## Grid model

```dart
final class GridLine {
  final List<InlineToken> leftMargin;   // before the first bar
  final List<GridToken> tokens;         // in source order
  final List<InlineToken> rightMargin;  // after the last bar
  final GridStrum? strum;               // S: with bars, s: without
}

sealed class GridToken {}   // GridBar, GridCell, GridRepeat
// GridBar:    | || |. |: :| :|:, volta number, "align" for :|2>
// GridRepeat: % (one measure), %% (two measures)
// GridCell:   one or more parts, split at ~

sealed class GridCellPart {}
// GridChord (text and Chord?), GridEmpty (.), GridSlash (/), GridStrumMark
```

- A line without a bar is all left margin.
- A name that is no chord keeps its text, and its `Chord` is null.
- `Section.gridShape` gives the shape in force: written, carried over, or
  `1+4x4+1`. `Section.gridAttributes` stays the values as written.
- A new stage `lib/src/grid/` stands between `inline` and `ast`. This needs a
  new ADR and an update of ADR 0004.

## Known gaps

| Gap | Verdict | Reason |
|---|---|---|
| Grid as typed values | 0.10.0 | H1-H5 |
| A directive closes at the first `}` | 0.10.0 | A1 |
| A directive inside a grid | 0.10.0 | H3 |
| `%{…}` in `{define}` | 0.10.0 keeps the text whole (A1); its evaluation stays a limit | rendering |
| `%{…}` in lyrics, comments and labels | limit, not written down today | rendering |
| Pango markup in lyrics and comments | limit | rendering; the text is kept |
| `{pagetype}` | limit | the page itself says "Not implemented" |
| `{transpose}` for ABC | limit | the reference hands the number to the ABC program |
| Preprocessors by line type | limit | configuration of the program, not the file format |
| `settings.wraplines`, `settings.maj7delta` | limit | rendering |
| `settings.choruslabels` | limit | the app has the label and decides how to show it |
| Chords over lyrics | limit | a separate converter in the reference |

## Areas

| Area | Result |
|---|---|
| Section names, short forms, custom sections, wrong or missing ends, nesting | right |
| Labels, `{chorus}` recall, song boundaries | fix: B1, B2, C1-C5 |
| Grids | fix: H1-H5 |
| `tab`, `abc`, `ly`, `svg`, `textblock` bodies | right, except A3 and C1 |
| Directive names, aliases, case, continuation lines | right |
| Braces, quoting, attributes | fix: A1, A2, B3 |
| Selectors on every kind of directive, negation | right, except C3 and G1 |
| `{sorttitle}`, `{sortartist}`, `{tag}`, `{capo}`, several `{key}`, `{time}`, `{tempo}` | right; the position is in `Directive.span` and `Line.span` |
| Other metadata | fix: D1-D7 |
| `{define}` base-fret, frets, fingers, keys, copy, copyall, display, diagram | right for valid input; E2-E4 for the rest |
| `{chord}` | fix: E1 |
| Formatting | fix: F1-F3; `Song.formatting` holds the last value, the position is in `Directive.span` |
| `{titles}`, `{diagrams}`, `{image}` | fix: B3-B6 |
| `{columns}`, page and column breaks | right |
| Chordii forms | right, except B4 |

Left alone, and to be written down as our own behaviour:

- `{sov: "Text"}` loses its quotes here; the reference prints them.
- A line that ends with `\\` ends with a backslash here; the reference joins
  it with the next line.
- `{ns}` ends a hidden section here; the reference skips it and merges two
  songs.
- `{tempo: 120.5}` and `{year: c. 1939}` give a diagnostic; the text stays in
  `Song.directives`.

## Checklist against chordpro.org

1. §1.7 and §16 say a directive closes at the first unescaped `}`. No page
   says so. The Introduction says a directive line ends with `}`.
2. §6.1 (`\n` in labels), §7 (metadata selectors), §8.2 (place of `{chord}`),
   §9 (empty value resets) and the `{image: "<filename>"}` form are ticked,
   but the library does not do them. They go back to `[ ]` until their PR.
3. §1.11 has `settings.choruslabels` open, §6.3 has it ticked. It is open.
4. Missing: metadata `autosplit`, several `{album}`, TAB to space, the grid
   shape carried over from the preceding grid.
5. `grille` cites a page that is not on the site of 6.111.1, and the
   reference has it disabled (Song.pm:1625). Mark it as not in the format.

## For the note-names session

Found here, not changed here:

- `%{artist}` in a lyric line is torn into text and an inline directive.
- `[<b>C</b>]` and `[<span …>D</span>]` are not read as chords, so they do not
  transpose. The reference reads them.
- `[(F)]` is not read as a chord. The reference reads `F` in parentheses.
- Chords in `{c: …}` stay text.
- `{define: [Am]}` and `{chord: [G]}` do not move with `Song.transposed`.
- `{key: [C]}` reaches the transposition of the key with its brackets (D6
  fixes the parsing side).

## Order of the pull requests

Each is a draft against `main`, tests first, with its checklist item, audit
test, `limitations.md` and CHANGELOG entry.

1. `docs(spec)`: the agreed checklist corrections and the new limits.
2. `fix(directive)`: A1-A4.
3. `fix(assembler)`: C1-C5.
4. `fix(directive)`: B1-B6.
5. `feat(ast)`: D1-D7.
6. `feat(ast)`: E1-E4.
7. `fix(ast)`: F1-F3.
8. `feat(assembler)`: G1.
9. `feat(grid)`: H1, H3-H5.
10. `feat(ast)`: H2, after note-names has merged its part of `song.dart`. The
    grid chords move in every view of the song that moves the others.

Two to eight touch the same files, so each starts from `main` once the one
before it is merged.
