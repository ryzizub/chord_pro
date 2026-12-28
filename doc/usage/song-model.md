# What a `Song` contains

- **`metadata`** — typed `Metadata`: titles, sortTitles, subtitles, artists, sortArtists, composers, lyricists, arrangers, copyrights, albums, year, keys, times, tempos, duration (decoded by `durationValue`), capo, transpose (plus `transposeQualifier`), columns, tags, plus an `other` map for anything custom. The multi-valued fields preserve source order; convenience getters `key` / `time` / `tempo` / `sortTitle` / `sortArtist` return the first entry, and `album` / `copyright` hold the last directive as written.
- **`sections`** — ordered `Section`s for verse, chorus, bridge, tab, grid, abc, ly, svg, textblock, grille, custom environments, and loose lines. Each section exposes `label`, `attributes`, plus typed `gridShape`, `gridAttributes` and `textblockAttributes` where applicable.
- **`chordDefinitions`** — parsed `{define}` bodies including `display`, `format`, `keys`, `copy`, `copyall`, `diagram`, and the bracketed `[Name]` form, which moves with the song. A `{chord}` defines nothing: it is a line of its section, with the same type in `Line.chordDiagrams`.
- **`formatting`** — typed font / size / colour overrides for chord, text, title, chorus, label, and friends, as they are at the end of the song.
- **`directives`** — the raw directive stream in source order.
- **`customExtensions`** — `x_*` namespaced directives.
- **`tocSuppressed`** — `true` when `{ns toc=no}` requested the song be omitted from the table of contents.
- **`titlesAlignment`** — typed `{titles}` alignment hint.
- **`diagrams`** — typed `{diagrams}` (or `{g}`) setting (`enabled` flag plus position enum).
- **`pitchAt(span)`** — the key, capo and transposition in effect at a line; **`pitchChanges`** lists every place where one of them changes.
- **`transposed(semitones, {accidentals, forceCommonKeys})`** — returns a copy with every chord shifted and named by the new key. Set `accidentals` to write only sharps or only flats, and `forceCommonKeys: true` to replace an uncommon key by its common name (`keys.force-common`).
- **`resolved({semitones, accidentals, forceCommonKeys, decapo})`** — returns a copy with the chords as they are played: each `{transpose}` is applied, and the `{capo}` too with `decapo: true` (`settings.decapo`).
- **`recalledChorus(section)`** — the chorus that a `{chorus}` section repeats, in a resolved song at the pitch of the recall.

See also: [parsing](parsing.md), [transposing and selectors](transposing.md), [parser options](options.md).
