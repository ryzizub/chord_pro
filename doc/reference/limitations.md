# Known limitations

- Pango-style markup (`<b>`, `<i>`, `<span …>`, `<sym …/>`, `<img …/>`, `<strut …/>`) inside lyrics and comments is preserved verbatim — no inline parsing or rendering.
- `{define format="…"}` is captured as a typed `String` but the `%{…}` substitutions inside it are not interpreted (rendering concern).
- The directive parser closes on the first unescaped `}`, so attribute values cannot themselves contain a literal `}`.
- `%{…}` metadata substitutions in lyrics, comments, labels and directive values are not resolved (rendering concern).
- A TAB character is kept as it is; the spec turns it into one space.
- `\n` in a label does not start a new line: `label="Verse 1\nAll"` is read as `Verse 1nAll`.
- `{image: "score.png"}` without `src=` leaves `ImageDirective.src` null. Write `{image: src="score.png"}`.
- A metadata value is not split at `; `: `{artist: A; B}` is one artist. Use one directive for each value.
- Only the last `{album}` is on `Metadata.album`; the others are in `Song.directives`.
- `{tempo}`, `{year}` and `{capo}` take whole numbers only. Another value, such as `{tempo: 120.5}`, is reported and stays in `Song.directives`.
- `{chord}` has no line of its own in the song body. It is an entry in `Song.chordDefinitions`, and its position is in `Song.directives`.
- An empty formatting directive (`{chordcolour}`) does not go back to the previous value on `Song.formatting`.
- A selector is not matched against metadata: `{comment-artist: …}` is active only when the caller passes `artist` in `selectors`.
- A `{start_of_grid}` without a shape has no shape values on `Section.gridAttributes`; the shape of the preceding grid is not carried over.
- `{pagetype}` lands in `Song.directives` only — no typed access.
- The `[^]` chord-recall operator (ChordPro 6.070, experimental) is emitted as a `ChordRecallToken` in the inline token stream; advancing the active cc-set cursor is a rendering concern.
- `{start_of_grid}` bodies are captured verbatim, so the grid token vocabulary (`.` empty cell, `/` play-here, `~` multi-chord cell, bar and volta symbols, `%`/`%%` repeats, and the 6.080 strum indicators) is not surfaced as tokens, and `Song.transposed` leaves chords inside a grid at their original pitch. Because
the body is verbatim, a grid line starting with `{` is body text rather than a
directive, matching the delegated environments; the reference implementation
reaches its generic directive branch for grid lines.
- `{transpose}` does not cascade into `{start_of_abc}` bodies, which the spec says it should; ABC bodies are handed to the delegate exactly as written. Use the ABC `%%transpose` directive instead.
- A single letter next to another word is not read as a chord, because `[A tempo]` and `[B section]` look the same. The C of `[C stop]` does not move; the parser reports `DiagnosticCode.unknownChord`. Write `[C] [*stop]` or `[C (stop)]`.
- A bracket is left as written and reported when only some of its chords can be read, because a transposition would move only those: `[D/F#G]`, `[Am riff!G7]`. So is one where a chord name is also a word (`[Bb Es hold]`, `[Go to Am]`), or where a single letter next to a word may be a label (`[Verse A: Am F]`, `[E-Bow Hm]`, `[Am C riff]`). Punctuation keeps them apart: `[Intro: G Am C]` moves. A number is no such letter: `[Verse 1 Am]` moves too. A label in parentheses after a chord does move, `[Am (A part)]` to `[Bm (B part)]`, because it looks like `[Am (or C)]`. Write `[Am] [*A part]`. A chord that runs into a word, such as the `Amriff` of `[Amriff G7]`, is taken for a word.
- A chord name that markup splits, such as `[D<sup>aug</sup>]`, is not read as a chord. The format does not allow it. Write `[<b>Daug</b>]`.
- A bracketed word that is spelled like a chord is read as one: `[Do]` is D diminished, as in the reference implementation, and `[Go]` and `[Halt]` are chords too. Write such a word as an annotation (`[*Go]`).
- The `notes` configuration has no surface, so only the common notation is read. In a German song `B` is B natural and not B flat; see [German songs](../features/chords.md#german-songs) for a way around it. Latin and solfège names (`Do`, `Re`, `Mi`) are not read as notes.
- Chord-over-lyrics legacy auto-conversion (`chords-over-lyrics/`) is not implemented; supply ChordPro-format input.
- The `preprocessors` hook applies a single rewrite function to every source line. Selective preprocessing by line type (`parser.preprocess.directive`, `parser.preprocess.songline`, `parser.preprocess.env-<name>`), regex patterns, and the `flags`/`select` rewrite-item keys have no surface.
- Configuration-only switches (`settings.wraplines`, `settings.choruslabels`, `settings.maj7delta`) have no surface — the parser uses the ChordPro 6.100 defaults.
