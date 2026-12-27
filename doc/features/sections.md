# Sections

- Built-in environments: `verse` / `sov`, `chorus` / `soc`, `bridge` / `sob`, `tab` / `sot`, `grid` / `sog`.
- `tab` and `grid` bodies, and the delegated `abc`, `ly`, `svg`, `textblock` and `grille` bodies, are captured verbatim: `Line.kind` is `LineKind.verbatim` and the text is on `Line.verbatim`. Nothing inside them is tokenized, so chords there are not transposed either — see [known limitations](../reference/limitations.md).
- Custom `start_of_<name>` / `end_of_<name>` sections preserved with their custom kind.
- `label="…"` attribute parsed for every `{start_of_*}` (alongside the legacy bare-value form, where the whole value is the label). `\n` in a label starts a new line.
- `{start_of_grid}` exposes typed `shape` (left+measures × beats+right), `cc` (plus decoded `ccName` / `ccProgression` for the 6.070 `cc="Name:C1 C2 …"` form), and `label` via `Section.gridAttributes`.
- `{start_of_textblock}` exposes the full ChordPro 6.050 attribute set (textblock-specific plus image-inherited) via `Section.textblockAttributes`.
- `{chorus}` recall accepts all four spec forms — `{chorus}`, `{chorus: Final}`, `{chorus: label="Final"}`, `{chorus label="Final"}`. `Song.recalledChorus` gives the chorus that it repeats. Inside an open section it is ignored and reported as `chorusRecallInsideSection`.

See also: [walking sections and lines](../usage/parsing.md).
