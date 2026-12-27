# Directives

Facts per the [ChordPro directive reference][cp_directives].

A directive line starts with `{` and ends with `}`, so a value may contain a `}`: `{comment: a } b}`.

- **Metadata** — `title` / `t`, `sorttitle`, `subtitle` / `st`, `artist`, `sortartist`, `composer`, `lyricist`, `arranger`, `copyright`, `album`, `year`, `key`, `time`, `tempo`, `duration`, `capo`, `transpose` (with optional `s`/`f`/`k`/`#`/`b`/`♯`/`♭` qualifier), `columns` / `col`, `tag`, plus `{meta: key value}` desugaring. Every item can have several values: repeat the directive, or separate them with `; ` (`{artist: A; B}`; not in `{title}` and `{subtitle}`). There is one `sorttitle` per `title`, and each `{key}` applies from its source position. Auto-generated names (`_key`, `key.print`, `today`, `instrument`, `user`, `page`, …) are reserved.
- **Comments** — `{comment}`, `{ci}`, `{cb}`, `{highlight}` emit as in-flow comment lines. One without text adds no line.
- **Images** — `{image: …}` parsed into a typed `ImageDirective` with full attribute coverage: `src` (also as the bare first word, `{image: "score.png"}`), `width`, `height`, `scale`, `align`, `border`, `bordertrbl` (`trbl=` accepted as alias), `title`, `label`, `href`, `id`, `chord`, `type`, `x`, `y`, `spread`, `center`, `persist`, `omit`, plus a validated `anchorEnum` (`paper` / `page` / `allpages` / `column` / `float` / `line`).
- **Layout breaks** — `{new_page}`, `{new_physical_page}`, `{column_break}` / `{colb}` emit as in-flow layout breaks.
- **Columns** — each `{columns: N}` / `{col: N}` emits an in-flow `LineKind.columns` line, because it applies from the point where it is used. `Metadata.columns` holds the last value only.
- **Chord diagrams** — `{chord: Am}` emits an in-flow `LineKind.chordDiagrams` line with a `ChordDefinition`; `{chord}` directives that follow each other share one line. `{define}` adds to `Song.chordDefinitions` instead.
- **Output / song boundary** — `{new_song}` / `{ns}` starts the next song, also when the end directive of a section is missing. `{ns toc=no}` (or `toc=false` / `toc=0`) sets `Song.tocSuppressed`. `{titles: left|center|right}` and `{diagrams: on|off|top|bottom|right|below}` (with the legacy names `{grid}` / `{g}`, and `{no_grid}` / `{ng}` for `off`) become typed song-level settings.
- **Formatting** — `chordfont`, `textsize`, `titlecolour`, … reduce into `FormattingSettings`. Both `colour` and `color` accepted. One without a value goes back to the previous value, `{textfont: sans 13}` sets font and size, and the `text` settings apply to the chorus too.
- **Custom** — `x_*` extensions preserved on `Song.customExtensions`.

[cp_directives]: https://www.chordpro.org/chordpro/chordpro-directives/
