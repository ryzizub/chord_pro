# 0010. A song boundary ends any open environment

- Status: Accepted
- Date: 2026-12-27

## Context

[ADR 0004](0004-lossless-directive-stream.md) says that inside a verbatim
environment only the matching `end_of_X` is a directive. That made
`{new_song}` body text there, so one missing `{end_of_tab}` swallowed the
rest of a songbook. The reference implementation tests for the boundary
before it looks at the open environment (`Song.pm:477`).

A boundary at the start or the end of a file also made an extra, empty song,
and a boundary whose selector does not apply still split the file.

## Decision

`addLine` tests for a song boundary first, before the suppressed-section and
open-verbatim branches of [ADR 0009](0009-assembler-as-dispatch-methods.md).
The open section is closed and reported as unterminated.

- A text environment (`tab`, `abc`, `ly`, `svg`, `textblock`, `grille`)
  recognises the boundary only with nothing before its name, the same rule
  as for its end directive. `{ ns }` stays body text there.
- A boundary starts a song only when something came before it. Otherwise it
  belongs to the song that it starts.
- A boundary whose selector does not apply is ignored, like every other
  directive. It stays in `Song.directives`.

The rest of ADR 0004 stands.

## Consequences

- A missing end directive costs one section and not the songs after it.
- `Song.directives` of the first song may start with a `new_song`.
- The reference implementation splits at `{new_song-sel}` for every
  selector. The page says that all directives can be selected, and we follow
  the page.
