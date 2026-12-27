# Non-spec extensions

The parser is more lenient than the published spec in a few places. Each extension is opt-in by simply being present in your input — files parse either way, but the named feature is **not** required by ChordPro itself.

| Extension                       | Spec equivalent      | Notes                                                  |
|---------------------------------|----------------------|--------------------------------------------------------|
| `H` letter root                 | `B`                  | German notation for B natural.                         |
| `♯` (U+266F), `♭` (U+266D)      | `#`, `b`             | Unicode accidentals.                                   |
| `ø`, `°`                        | `h`, `0` / `dim`     | Half-diminished and diminished glyphs.                 |
| `NC`, `N.C.`, `N.C`             | —                    | No-chord markers; spec is silent.                      |
| Backslash escapes inside lyrics | —                    | Escape `[`, `]`, `{`, `}`, `\` inside lyric lines.     |
| Mid-lyric `{…}` directives      | —                    | Spec requires directives to occupy a whole line. A line that starts with `{` and ends with `}` is one directive, as in the spec. |
| `{name-!sel}`, `{name+sel}`     | `{name-sel!}`        | Legacy negative-selector forms; new files use the spec form. |
| `{start_of_grille}` … `{end_of_grille}` | `{start_of_grid}` | Read as `SectionKind.grille` with a verbatim body. chordpro.org has no page for it, and the reference implementation has it disabled. |
| Quotes around a bare label, `{sov: "Verse 1"}` | `{sov: Verse 1}` | The quotes are left out of the label; the reference implementation prints them. |
| `\\` at the end of a line      | —                    | A backslash that ends the line; the reference implementation joins the next line to it. |
| `{eot }`, `{eot:}` and `{EOT}` in a tab, and the same forms in `abc`, `ly`, `svg` and `textblock` | `{eot}` | They end the section; the reference implementation keeps such a line as text. Something before the name, `{ eot }`, keeps it as text in both. |
| A backslash in the file name of `{image}` | — | It stays, as in the example `"C:\Users\Me\Documents\myimage.png"` of the page; the reference implementation drops it in quotes. `\\`, `\"` and `\'` are escapes in both. |
| `no` before a bare attribute, `{image: x.png nocenter}`, `{ns notoc}` | `center=0`, `toc=no` | `nocenter`, `no-center` and `no_center` turn `center` off, as in the reference implementation. |
| `base-fret 0` in a `{define}`  | `base-fret 1`        | Read as `1`, as in the reference implementation.       |
| `BASE-FRET`, `Frets` in a `{define}` | `base-fret`, `frets` | The attribute names match in any case; the reference implementation knows only lower case. |
| `{define: [C] frets …}`        | —                    | "In this case not other attributes may be specified", so it is reported and left out; the reference implementation warns and keeps the name without the attributes. |
| `{chord: A diagram off}`        | —                    | A line with `ChordDefinition.diagram` set to `off`, because `{chord}` takes every argument of `{define}`; the reference implementation rejects it. |
| `{chord: A}` `{key: C}` `{chord: B}` | —               | One line of diagrams; the reference implementation starts a second one after a metadata directive. |
| `{meta: mood happy}`            | —                    | An item of any name is kept in `Metadata.other`, and `{comment-mood: …}` sees it. The reference implementation does so only with `metadata.strict` off. |
| `{capo: 2}` `{capo: 0}`          | —                    | The capo is `0`, for `Metadata.capo` and for a `-capo` selector; the reference implementation ignores `{capo: 0}` and keeps `2`. |
| `{key: C; D}`                   | —                    | Both keys, as for every other item (`metadata.autosplit`); the reference implementation takes only the first of them. |
| `{textsize: 14pt}`, `{textsize: big}` | `{textsize: 14}` | The value of a size stays as written; the reference implementation warns and ignores it. |
| `{textfont: a}` `{textsize: 9}` `{textfont}` | — | The size stays. The page says that `{textfont}` "will also reset the size"; as in the reference implementation, it does so for a size that a font directive set. |
| Two songs of which the first has only metadata, `{title: A}` `{ns}` `{title: B}` | — | They are two songs, because "the current song, if any, is complete"; the reference implementation joins them. |
| A grid line that starts with `:\|`, or has it after the left margin, as in `A :\| C . \|` | — | The first bar line is the end of a repeat; the reference implementation puts the `:` into the left margin. |
| `{`, `}` and `}{` in a grid line | `\|:`, `:\|`, `:\|:` | The older repeat symbols, as in the reference implementation. |
| `*text` in a cell of a grid    | —                    | The text without the `*`, as `[*text]` in lyrics and as in the reference implementation. |
| `{start_of_grid: 4x0}`         | —                    | A shape without cells is reported as `invalidNumericValue`, like `0`, and the preceding shape applies; the reference implementation takes it. |
| `{new_song}` in a section hidden by its selector | —  | Starts the next song; the reference implementation skips it and joins the two songs. |
