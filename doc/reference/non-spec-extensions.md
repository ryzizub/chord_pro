# Non-spec extensions

The parser is more lenient than the published spec in a few places. Each extension is opt-in by simply being present in your input — files parse either way, but the named feature is **not** required by ChordPro itself.

| Extension                       | Spec equivalent      | Notes                                                  |
|---------------------------------|----------------------|--------------------------------------------------------|
| `H` letter root                 | `B`                  | German notation for B natural. The reference reads it only with its German or Scandinavian `notes`. |
| `Cb`, `Fb`, `E#`, `B#`, `Ces`, `Fes`, `Eis` | `B`, `E`, `F`, `C` | White keys written with an accidental. The reference takes them for no chord. |
| `F##`, `Bbb`                    | `G`, `A`             | Double accidentals. Before 5, 9, 11 or 13 the second sign belongs to the degree: `Bbb5` is `Bb` with `b5`. |
| `C/g`                           | `C/G`                | A bass in lower case. It stays in lower case when transposed; the reference leaves it at its old pitch. |
| `♯` (U+266F), `♭` (U+266D)      | `#`, `b`             | Unicode accidentals.                                   |
| `ø`, `°`, `o`                   | `h`, `0` / `dim`     | Half-diminished and diminished signs.                  |
| `major`, `ma`, `minor`          | `maj`, `min`         | Other spellings of the qualifiers.                     |
| `C7(b9)`, `CM7`, `C7M`, `CΔ7`, `C7+5`, `C*` | —        | Extensions beyond the built-in list of the reference, as long as each word in them belongs to a chord name (`maj`, `sus`, `add`, `omit`, `alt`, …). |
| `{key: A minor}`, `{key: D dorian}`, `{key: Es-Dur}`, `{key: C/Am}`, `{key: Cb}` | `{key: Am}` | Other ways to name a key. The reference reports an invalid key and ignores the directive. |
| `NC`, `N.C.`, `N.C`             | —                    | No-chord markers; spec is silent.                      |
| Backslash escapes inside lyrics | —                    | Escape `[`, `]`, `{`, `}`, `\` inside lyric lines and comments. Any other backslash is text, as in `AC\DC`. |
| `[G C]`, `[C-G]`, `[Am riff]`, `[G (hold)]` | `[G] [C]`, `[Am] [*riff]` | Several chords or a remark in one bracket. The reference reads no chord in them, and moves only the first one. |
| Mid-lyric `{…}` directives      | —                    | Spec requires directives to occupy a whole line. A line that starts with `{` and ends with `}` is one directive, as in the spec. |
| `{name-!sel}`, `{name+sel}`     | `{name-sel!}`        | Legacy negative-selector forms; new files use the spec form. |
| `{start_of_grille}` … `{end_of_grille}` | `{start_of_grid}` | Read as `SectionKind.grille` with a verbatim body. chordpro.org has no page for it, and the reference implementation has it disabled. |
| Quotes around a bare label, `{sov: "Verse 1"}` | `{sov: Verse 1}` | The quotes are left out of the label; the reference implementation prints them. |
| `\\` at the end of a line      | —                    | A backslash that ends the line; the reference implementation joins the next line to it. |
| `{eot }`, `{eot:}` and `{EOT}` in a tab, and the same forms in `abc`, `ly`, `svg` and `textblock` | `{eot}` | They end the section; the reference implementation keeps such a line as text. Something before the name, `{ eot }`, keeps it as text in both. |
| A backslash in the file name of `{image}` | — | It stays, as in the example `"C:\Users\Me\Documents\myimage.png"` of the page; the reference implementation drops it in quotes. `\\`, `\"` and `\'` are escapes in both. |
| `no` before a bare attribute, `{image: x.png nocenter}`, `{ns notoc}` | `center=0`, `toc=no` | `nocenter`, `no-center` and `no_center` turn `center` off, as in the reference implementation. |
| `base-fret 0` in a `{define}`  | `base-fret 1`        | Read as `1`, as in the reference implementation.       |
| `base-fret` and `keys` of 24 and more in a `{define}` | — | Read as written, because the page names no upper limit; the reference implementation reports them as out of range and shows no diagram, but takes them in a `{chord}`. |
| `BASE-FRET`, `Frets` in a `{define}` | `base-fret`, `frets` | The attribute names match in any case; the reference implementation knows only lower case. |
| `{define: [C] frets …}`        | —                    | "In this case not other attributes may be specified", so it is reported and left out; the reference implementation warns and keeps the name without the attributes. |
| `{chord: A diagram off}`        | —                    | A line with `ChordDefinition.diagram` set to `off`, because `{chord}` takes every argument of `{define}`; the reference implementation rejects it. |
| `{chord: A}` `{key: C}` `{chord: B}` | —               | One line of diagrams; the reference implementation starts a second one after a metadata directive. |
| `{meta: mood happy}`            | —                    | An item of any name is kept in `Metadata.other`, and `{comment-mood: …}` sees it. The reference implementation does so only with `metadata.strict` off. |
| `{capo: 2}` `{capo: 0}`          | —                    | The capo is `0`, for `Metadata.capo` and for a `-capo` selector; the reference implementation ignores `{capo: 0}` and keeps `2`. |
| `{textsize: 14pt}`, `{textsize: big}` | `{textsize: 14}` | The value of a size stays as written; the reference implementation warns and ignores it. |
| `{textfont: a}` `{textsize: 9}` `{textfont}` | — | The size stays. The page says that `{textfont}` "will also reset the size"; as in the reference implementation, it does so for a size that a font directive set. |
| Two songs of which the first has only metadata, `{title: A}` `{ns}` `{title: B}` | — | They are two songs, because "the current song, if any, is complete"; the reference implementation joins them. |
| A grid line that starts with `:\|`, or has it after the left margin, as in `A :\| C . \|` | — | The first bar line is the end of a repeat; the reference implementation puts the `:` into the left margin. |
| `{`, `}` and `}{` in a grid line | `\|:`, `:\|`, `:\|:` | The older repeat symbols, as in the reference implementation. |
| `C,G`, `\|C` in a cell of a grid | `C~G`, `\| C` | Read as chords that move with the song, as in a bracket. The reference implementation moves only the first name of `C,G` and takes `\|C` for no chord. |
| `*text` in a cell of a grid    | —                    | The text without the `*`, as `[*text]` in lyrics and as in the reference implementation. |
| `{start_of_grid: 4x0}`         | —                    | A shape without cells is reported as `invalidNumericValue`, like `0`, and the preceding shape applies; the reference implementation takes it. |
| `{new_song}` in a section hidden by its selector | —  | Starts the next song; the reference implementation skips it and joins the two songs. |

## Differences from the reference implementation

Checked against ChordPro 6.111.1.

- **A space before the colon**, as in `{title : A}`, belongs to the separator in every directive, as the page says. The reference reads it so only in metadata other than `{title}` and `{subtitle}`. Elsewhere it keeps the colon: the title is `: A`.
- **A colon that starts a value** stays in it: `{artist: :A}` is `:A`. The reference drops it in metadata other than `{title}` and `{subtitle}`.
- **Words are never transposed.** The reference reads `[Chorus]` as no chord, but transposes it to `[Dhorus]` all the same, because it accepts any extension while it transposes. Here a word stays as written.
- **Chords are named by the key of the song.** From C to F, `Eb` is `Ab` and `E/G#` is `A/C#`. The page of `{transpose}` asks for sharps on the way up and flats on the way down, so the reference gives `G#`. Here that rule only applies to a song without a `{key}`.
- **A written key keeps its name while the song does not move**, also after full octaves: `{key: D#}` stays `D#` and `{key: Ebm}` stays `Ebm`. The reference changes them to `Eb` and `D#m` at once. `forceCommonKeys: true` does so for a key with more than six accidentals.
- **A `{key}` that names no key** gives `DiagnosticCode.invalidKey` and stays on the song as written. The reference reports it and ignores the directive, so the key before it stays in effect.
- **A `{key}` in lower case** gives the same diagnostic, but it is read and moves with the chords: `{key: am}` up two semitones is `bm`. The reference ignores it too.
- **`{transpose: 0}`** counts as a transposition, so a bare `{transpose}` after it cancels it and not the one before. The page says that it cancels the current transposition. The reference skips a zero.
- **A bass is named from its chord**, also in a song without a `{key}`: `[C/E]` down one semitone is `[B/D#]`, because the third of B is D sharp. The reference names it by the direction alone and gives `[B/Eb]`.
- **`{transpose}` without a letter** follows the `{key}` in `Song.resolved`, like `{transpose: 3k}`. Without a key the sign of the sum of all transpositions decides, as in the reference: after `{transpose: -1}` and `{transpose: 3}` the chords have sharps.
- **`{transpose: 3s}` and `{transpose: 3f}`** only choose the names of the chords. The key keeps its usual name: `{key: C}` is `Eb` with either of them.
- **`{define: [C]}`** moves once. The reference moves it twice: with it in the song, `[C]` up two semitones comes out as `[E]`.
- **`{capo: 0}`** takes the capo off from that line on. The reference ignores it.
- **Minor keys are named after their relative major key:** `C#m`, `D#m`, `F#m`, `G#m` and `Bbm`. The reference writes `Dbm`, `D#m`, `Gbm`, `G#m` and `A#m`, three of which have more than six accidentals.
- **`[C/x]`** keeps its slash part and moves to `[D/x]`. The reference does the same only while it transposes.
- **An altered degree never joins the root.** `Bbb5` up two semitones is `C(b5)`. The reference gives `Cb5`, which reads as C flat with a fifth.
