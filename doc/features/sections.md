# Sections

- Built-in environments: `verse` / `sov`, `chorus` / `soc`, `bridge` / `sob`, `tab` / `sot`, `grid` / `sog`.
- `tab` bodies, and the delegated `abc`, `ly`, `svg`, `textblock` and `grille` bodies, are captured verbatim: `Line.kind` is `LineKind.verbatim` and the text is on `Line.verbatim`. Nothing inside them is tokenized, and only the end directive and `{new_song}` are directives.
- `grid` lines have their text on `Line.verbatim` too, and on `Line.grid` their bar lines, voltas, cells, repeats, strum marks and margins as typed values — see [reading a grid](../usage/parsing.md#read-a-grid). Directives between them work. Chords in a grid are not transposed yet, see [known limitations](../reference/limitations.md).
- Custom `start_of_<name>` / `end_of_<name>` sections preserved with their custom kind.
- `label="…"` attribute parsed for every `{start_of_*}` (alongside the legacy bare-value form, where the whole value is the label). `\n` in a label starts a new line.
- `{start_of_grid}` exposes the shape that applies (left+measures × beats+right) on `Section.gridShape`: its own, else that of the preceding grid, else `1+4x4+1`. `Section.gridAttributes` has the attributes as written, with `cc` (plus decoded `ccName` / `ccProgression` for the 6.070 `cc="Name:C1 C2 …"` form).
- `{start_of_textblock}` exposes the full ChordPro 6.050 attribute set (textblock-specific plus image-inherited) via `Section.textblockAttributes`.
- `{chorus}` recall accepts all four spec forms — `{chorus}`, `{chorus: Final}`, `{chorus: label="Final"}`, `{chorus label="Final"}`. `Song.recalledChorus` gives the chorus that it repeats. Inside an open section it is ignored and reported as `chorusRecallInsideSection`.

See also: [walking sections and lines](../usage/parsing.md).
