---
paths:
  - "lib/src/assembler/**"
---

# Assembler

`assemble` is the only stateful stage. Keep it a single forward pass.

- Branch order in the main loop is load-bearing: song boundary →
  suppressed-section body → open text body → song-level settings →
  selector gate → definitions → chorus recall → section start/end →
  comment/layout/image → fallthrough. A new directive gets a branch in the
  right slot, not at the top.
- Every directive is appended to the song's directive stream before a branch
  decides what else to do with it, including selector-suppressed ones. Never
  `continue` past that append. Inside a text body (tab, abc, ly, svg,
  textblock, grille) only the matching `end_of_X` and a song boundary
  (ADR 0011) are directives; every other line, brace-leading or not, is body
  text. A grid runs its directives like a verse does (ADR 0013).
- Selector-suppressed content is flagged (`Section.isSelectorSuppressed`),
  never dropped. The assembler decides at the directive whether a selector
  applies (ADR 0012); typed views reduce `visibleDirectives`.
- `finishSong()` flushes all per-song state. New per-song state must be reset
  there, or it leaks into the next `{new_song}`.
- Each branch carries a comment citing the spec page
  (`https://www.chordpro.org/chordpro/directives-…/`) or the reference
  implementation line (`Song.pm:1382`) that justifies it.
- A new config option is a named parameter threaded from `ChordPro.parse`
  and `ChordPro.parseSong` through `assemble` to the stage that needs it.
  No globals, no statics.
- Malformed input produces a `Diagnostic` with a new or existing
  `DiagnosticCode` and the directive's `SourceSpan`; it never throws.
- Anything the dispatch recognises by name must be in a spec ledger
  (`.claude/rules/spec-audit.md`).
