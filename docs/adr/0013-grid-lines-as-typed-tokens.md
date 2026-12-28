# 0013. Grid lines are typed tokens next to their text

- Status: Accepted
- Date: 2026-12-27

## Context

A `{start_of_grid}` body was verbatim text, like a tab. An app that shows a
grid had to parse it again to align the columns, and no program could move
its chords.

The grid page defines a small vocabulary: bar lines, voltas, chords, `.`,
`/`, `%`, `%%`, `~`, strum lines and margins. Its cells are separated by
spaces, so the inline tokenizer, which looks for `[…]`, does not fit.

[ADR 0004](0004-lossless-directive-stream.md) also treated every line of a
grid as text. The format does so for tabs and for the delegated environments
only (`Song.pm:622`, `Song.pm:642`). In a grid it runs directives
(`Song.pm:891`).

## Decision

- A new stage, `lib/src/grid/`, turns one line into a `GridLine`. It uses the
  `inline` stage for the margins, and `ast` uses it, so it stands between
  them.
- `Line.grid` holds the `GridLine`. `Line.kind` stays `LineKind.verbatim` and
  `Line.verbatim` keeps the text, so code that prints grids goes on working.
- `GridToken` and `GridCellPart` are sealed, so a `switch` over them is
  complete.
- A name that is no chord stays in the cell as text with a `null` chord. It
  is reported as `DiagnosticCode.unknownChord`, as in a lyric line.
- Directives in a grid work as they do in a verse.
- `Section.gridShape` is the shape that applies. `Section.gridAttributes`
  stays as written.

## Consequences

- A song has the text of a grid line twice, so a transposition changes both.
  `moveGridLine` puts the new names into the text and leaves the spaces
  between the cells as they are.
- A new token of the format is a breaking change, because the types are
  sealed.
- A brace-leading line in a grid is no longer text.
