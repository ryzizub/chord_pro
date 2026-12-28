# Source features

- ChordPro 6.01 scanner: trailing `\` line continuation and `\uXXXX` Unicode escapes anywhere in input text.
- ChordPro 6.060 brace-form `\u{X+}` Unicode escape (1+ hex digits, supports surrogate-pair recombination).
- Lines that start with `#` dropped. A `#` after a space is text.
- A TAB character is read as one space.
- `parser.altbrackets` configuration (`ChordPro.parse(..., altBrackets: '«»')`) reads the configured pair as chord brackets. The rewrite applies to lyric lines and to `Line.grid` only — directive values and verbatim text (`Line.verbatim` in `tab`, `grid`, `abc`, `ly`, `svg`, `textblock`, `grille`) keep the characters as written, so a song that uses `«»` as quotation marks is not mangled.
- `parser.preprocess` hook via `preprocessors:` — a `List<Preprocessor>` of `String Function(String line)` functions applied to every source line before scanning.
- `settings.notes` via `notesMode: true` — lowercase `a`–`h` accepted as letter-system chord roots.
- `settings.strict` via `strict: true` — emits a `DiagnosticCode.missingKey` warning for any song that declares no key (either `{key}` or `{meta: key …}`).
- `settings.decapo` via `decapo: true` on `Song.resolved()` — the `{capo}` is applied to the chords like a `{transpose}`.
- `keys.force-common` via `forceCommonKeys: true` on `Song.transposed()` and `Chord.transpose()` — a key with more than six accidentals gets its common name (`D#` is `Eb`), and the chords follow it.
- `[^]` chord-recall operator (ChordPro 6.070, experimental) emitted as `ChordRecallToken` in the inline token stream.
- Diagnostics with 1-based source spans and a stable `DiagnosticCode` for every problem — switch on the code rather than matching the message, which is prose and may be reworded.

See also: [using these options](../usage/options.md).
