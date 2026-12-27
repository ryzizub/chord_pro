# Correct chord names and transposition for 0.10.0

- Date: 2026-12-27
- Status: accepted on 2026-12-27, with the changes under "Decided"
- Baseline: chord_pro 0.9.0, ChordPro 6.111.1

## Goal

Every chord name is read as a musician reads it, and every transposition gives
the right pitch and the name a musician expects. Text that is no chord stays as
written.

In scope: `lib/src/chord/chord.dart`, `lib/src/inline/`,
`lib/src/ast/song.dart`, and the chords of a comment line. Small additions to
`assembler.dart` and `line.dart` are needed for D7 and D9.

Out of scope: grid bodies, sections, other directives, metadata.

## Decided

All recommendations below are accepted, with one change and six additions.

- **D4, name of the target key:** a minor key with six accidentals is `D#m`, as
  in the reference, not `Ebm`. It is the relative of `F#`, so the same song
  under `{key: C}` and `{key: Am}` gets the same names at +6. A written
  `{key: Ebm}` stays at +0.
- **Unknown chords are reported.** A bracket that is neither a chord nor an
  annotation, such as `[C stop]` or `[Chorus]`, gives a diagnostic once per name
  and song, as the reference warns. This lands in PR 4, when `[(C)]` and `[G C]`
  are read, so that they are never reported.
- **The direction of `{transpose}` without a letter** is the sign of the sum.
  After `{transpose: -1}` and `{transpose: 3}` it is sharps.
- **`resolved()` cannot apply twice.** On its result `pitchAt` has the
  transposition 0 and the key as moved, and no capo after `decapo`. A second
  `resolved()` returns an equal song.
- **`%{artist}` in a text** stays one piece of text. This lands in PR 4.
- **Name tests** cover every major and minor key into all twelve targets, with
  expectations written by hand from theory.
- `{key}` in a suppressed section and chords in grids belong to other work.
- §2.11 of the checklist is corrected to `strict`; nothing else changes there.

## Decisions

### D1. Which note names are roots

- A: only the names on the chords page and in `notes/common.json`.
- B: those, plus `Cb Fb E# B#`, `Ces Fes Eis`, `F##` and `Bbb`.

Recommended: **B**. `Ces` and `Fes` move correctly in 0.9.0 by accident, so A
would stop them. `Bis` stays a word (play it twice), as in the reference.

Details:

- `Asus4` and `Esus4` keep the root `A` and `E`.
- Doubled accidentals before an altered 5, 9, 11 or 13 belong to the
  extension: `Bbb5` is B flat with a flat five.
- When a moved root loses its accidental and the extension starts with one, the
  extension goes in parentheses: `Bbb5` +2 is `C(b5)`. 0.9.0 gives `Cb5`, which
  is another chord.
- A bass may be lower case and keeps its case: `C/g` +2 is `D/a`.
- The bass is what follows the last slash: `C6/9/G` has the bass `G`.
- Names come out as `#` and `b`, also for `Es`, `H` and `♯`. The reference does
  the same (`ChordPro-Configuration-Instrument`).
- In notes mode a lower case root stays lower case. 0.9.0 turns `f` into `G`.
- `ma7` is major. 0.9.0 reads `Cma7` as C minor.

### D2. A chord of only a bass (`/B`)

- A: `root` is `''`, `bass` is set, and a new getter `isRootless` says so.
- B: `root` becomes nullable. This breaks every user of `Chord.root`.

Recommended: **A**.

### D3. What is a chord and what is a word

- A: the closed list of extensions on the chords page. It rejects `C(b9)`,
  `CM7` and `C°`, so real chords would stop moving.
- B: every run of letters after the root must be a known chord word (`m`,
  `maj`, `sus`, `dim`, `alt`, `no3`, ...). Digits, signs and anything in
  parentheses are free.

Recommended: **B**. Measured with a prototype:

- It accepts all 1459 chord names in the reference's own configurations.
- It reads 40 of the 89 912 words in the macOS dictionary that start with A to H
  as chords. Nearly all are real names, such as `Am`, `Es` and `Dis`.
- `Chorus Bridge D.C. Fa Bis Coda Fine` stay as written.

A word gives a `ChordToken` whose `chord` is `null`, so its text is still there.
The same rule applies to Roman numerals: 0.9.0 reads `[Verse]` as the chord `V`
and `[Intro]` as `I`. `bVII` and `#IV` become Roman chords.

**`[Do]`** is D diminished in the reference's strict mode, next to `Bo` and
`F#o`. Recommended: keep it a chord. A song in Latin note names is a limitation.

**A chord with other words in the bracket:**

- `[G C]`, `[C-G]`, `[G x2]`, `[G (hold)]`: every chord moves.
- `[Am riff]`: moves, because `Am` cannot be anything else.
- `[A tempo]`, `[B section]`, `[C stop]`: a single letter and other words.
  Recommended: text, unchanged. The cost is that the C in `[C stop]` stays.

### D4. Names in a known key

- A: move every note by the interval of the key, letter and semitones. A song
  that writes `C G# A#` would become `D A# B#` in D.
- B: a note of the scale gets the name it has in the target scale, whatever the
  source wrote. Any other note keeps the sharp or flat the source chose.

Recommended: **B**. It gives the same names as A for a well spelled song, and it
does not make a badly spelled one worse: `C G# A#` becomes `D A# C`.

Details:

- The scale of a minor key includes the raised sixth and seventh.
- The bass is named from its root, so a third stays a third: `Ab/C` from C to D
  flat is `A/C#`.
- A double accidental becomes the plain name: `D#/F##` is `D#/G`.
- `E#` and `B#` are written only for a diminished chord or as a bass.
- Chords before the first `{key}` use the first key. A later `{key}` applies
  from its line.
- No semitones and no other option changes nothing. 0.9.0 turns `Bb` into `A#`.

**Flat sixth, third and seventh in flat keys.** B flat, E flat and A flat in C
become:

| Target | By theory | Plain |
| --- | --- | --- |
| E flat | `Db Gb Cb` | `Db Gb B` |
| A flat | `Gb Cb Fb` | `Gb B E` |
| D flat | `Cb Fb A` | `B E A` |

Recommended: **by theory**. It is never wrong. A caller who wants plain names
asks for `AccidentalPreference`.

**Name of the target key.** Recommended: `Db Eb F# Ab Bb` and
`C#m Ebm F#m G#m Bbm`. `F#` follows `keys.flats: false`. The reference writes
`D#m` for `Ebm`; its dominant would be `A#` with a double sharp.

**An explicit `AccidentalPreference`** is taken literally, for the key, the
roots and the basses.

### D5. Names without a key

- A: sharps in both directions, as in 0.9.0.
- B: sharps up and flats down, as `Directives-transpose` says.

Recommended: **B**. The bass is still named from its root: `Gm/Bb` +5 is
`Cm/Eb`, not `Cm/D#`.

### D6. `forceCommonKeys`

It picks the common name of the key when the other name has more than five
accidentals. The chords then follow the key (D4).

- `{key: E}` +0 changes nothing.
- `{key: D#}` +0 becomes `Eb`, and its chords move with it.
- On a single chord it does nothing unless the caller says the key. New optional
  parameter: `Chord.transpose(5, key: 'C')`.
- `transposeRoot` keeps it, because there the root can be a key.

The last part of audit test 1.11 asserts that a lone `D#` chord becomes `Eb`.
`Keys_And_Transpositions` speaks only of keys, so the test is wrong.

### D7. Chords in comments

- A: fill `Line.tokens` for a comment line. `Line.comment` stays the text.
- B: a new field `commentTokens`.

Recommended: **A**. After a transposition both agree. Code that collects chords
from `tokens` of all lines now also finds those in comments.

### D8. Brackets with more than a name

- `[(C)]` and `[<b>C</b>]`: `chord` is now set, `raw` keeps the wrapping.
- `[G C]`: new list `ChordToken.chords`. `chord` is `null` unless there is
  exactly one.
- `[D<sup>aug</sup>]`: the markup page calls it invalid, so it stays as it is
  and `chord` is `null`.
- `{define: [C]}`, `{chord: [C]}` and `{image: chord="[C]"}` move once.

### D9. `{transpose}`, key and capo at a line

New API:

```dart
final here = song.pitchAt(line.span);
here.key;            // as written
here.capo;           // 0 when there is none
here.transposition;  // the sum of {transpose} so far
here.printedKey;     // key.print
here.soundingKey;    // key.sound, with the capo

final played = song.resolved(semitones: 2);          // {transpose} applied
final sounding = song.resolved(decapo: true);        // and the capo too
final chorus = played.recalledChorus(recallSection); // at the pitch of the recall
```

- `Song.transposed` still moves only what is written, so a `{transpose}` in the
  song applies on top of it.
- `{transpose}` without a value returns to the previous one.
- `s` and `f` choose sharps and flats. `k`, and no letter in a song with a key,
  follow the key. The reference writes `D#` for `{key: C}` and `{transpose: 3}`.
- The preference of the caller wins over the letters.
- `{capo: 0}` takes the capo off. The reference ignores it.
- The positions are recorded in the assembler, because a finished `Song` no
  longer knows which selectors were active.

Alternative: only `pitchAt`, and every app applies it by itself. Not
recommended, because a recalled chorus after a key change is easy to get wrong.

### D10. `Metadata.transpose` after `Song.transposed`

0.9.0 resets it to 0, although the directive still stands and still applies.
Recommended: leave it as it is. Then +0 returns an equal song.

### D11. German notation

- A: an option after `notes.system: german`, on input and output.
- B: record the limit, with a `preprocessors` recipe that rewrites `B` and `H`.

Recommended: **B** for 0.10.0. A needs its own design. `B` never changes its
meaning by default.

## Pull requests

| # | Title | Decisions | After |
| --- | --- | --- | --- |
| 1 | `fix(chord)!: read every note name and leave words alone` | D1 D2 D3 D11 | |
| 2 | `feat(ast): tell the key, capo and transposition at a line` | D9 `pitchAt` | |
| 3 | `fix(chord)!: name transposed chords by their key` | D4 D5 D6 D10 | 1, 2 |
| 4 | `fix(inline): move chords in comments, markup and parentheses` | D7 D8 | 3 |
| 5 | `feat(ast): resolve {transpose} into the chords` | D9 `resolved` | 3, 4 |

Each one has its tests, CHANGELOG entries and `doc/` changes, and ends with the
`ship` skill as a draft.

## Tests

- **Pitch.** All roots and basses, the common qualities, both spellings, every
  shift from -11 to 11. The expected pitch is computed in the test from its own
  table; it imports nothing but the public API.
- **There and back.** The same pitches after +n and -n. +0 gives an equal song.
- **Names.** Written out by hand for all common major and minor keys: diatonic
  chords, secondary dominants, `bVII bIII bVI` and slash chords.
- **Words.** Section names, directions and Czech, German and French words stay
  as written.
- **Real chords.** A list of our own, so that none stops moving.
- **`{transpose}`.** Up, down, nested, restored, with each letter, with several
  keys and capos, with selectors, and with a recalled chorus.

## Changes for users (CHANGELOG, Breaking)

- `Chord.tryParse` returns `null` for a word such as `Chorus` or `Verse`.
- `accidentals` is nullable. Its default is the key, then the direction. Pass
  `AccidentalPreference.sharps` for the old result.
- `forceCommonKeys` no longer renames single chords.
- `Line.tokens` is no longer empty for a comment with chords.
- `Song.transposed` leaves `Metadata.transpose` alone.

## Ledgers

- `chordpro-spec-checklist.md` §2.11 says that relaxed chord names are the
  default. `ChordPro-Configuration-Generic` says `chordnames : strict`. The item
  needs a correction, and the checklist asks first.
- `non-spec-extensions.md`: `Cb Fb E# B#`, `Ces Fes Eis`, double accidentals,
  lower case basses, D3, D4 and `{capo: 0}`.
- `non-spec-extensions.md`, where the reference is musically wrong: `Eb` from C
  to F is `G#`; `{key: C#m}` prints `Dbm` and `{key: F#m}` prints `Gbm`;
  `[Cb]`, `[E#]` and `{define: [C]}`.
- `limitations.md`: German and Latin note names. The entry on `Chord.tryParse`
  and `[Hello]` goes away.
