# 0011. Selectors are applied where the directive stands

- Status: Accepted
- Date: 2026-12-27

## Context

[ADR 0004](0004-lossless-directive-stream.md) let every typed reduction
apply the selectors itself, over the finished directive stream. That works
while a selector is only a name in a set that the caller passes.

The format tries a selector in a third way too: as a metadata item that
"exists and has a 'true' value". The answer depends on what was declared
before the directive, so `{comment-artist: …}` can be hidden at the top of a
song and shown below `{artist: X}`. A reduction at the end of the song
cannot tell.

## Decision

The assembler decides once, when it reads the directive, whether the
selector applies. It keeps the metadata items declared so far in the current
song in `DeclaredMetadata`.

- `Song.directives` stays lossless and gets every directive.
- `visibleDirectives` gets only the directives that apply. `reduceMetadata`
  and `reduceFormatting` reduce that list and know nothing about selectors.
- A selector looks at the first value of an item, as the reference
  implementation does (`Song.pm:1572`), and at the last `{capo}`.

## Consequences

- There is one place that knows the rule instead of three.
- A new typed view reduces `visibleDirectives`, not `directives`.
- A consumer that walks `Song.directives` itself does not learn from it which
  directives applied. The lines, the sections and the typed views tell.
