# 0010. Transposed chords are named by their key

- Status: Accepted
- Date: 2026-12-27

## Context

A transposition by semitones gives a pitch, and most black keys have two
names. Version 0.9.0 wrote every one of them with a sharp unless the caller
asked for flats, so a song in F came out with `A#` and `D#`. The reference
implementation picks sharps or flats for the whole song: by the direction, by
the `s` / `f` letters of `{transpose}`, or by the key with `k`. No single
choice fits a real song. In C, `E/G#` needs a sharp and the borrowed `Ab` a
flat, and from C to F the reference turns `Eb` into `G#`.

## Decision

- With a `{key}` in effect, a chord is named by its place in that key. A note
  of the scale gets the name that it has in the scale of the new key. Any
  other note keeps the sharp or the flat of the source. The key itself gets
  the usual name with at most six accidentals, `F#` and `D#m` for six.
- `B`, `E`, `C` and `F` say nothing about a sharp or a flat, because people
  also write them for `Cb`, `Fb`, `B#` and `E#`. They count as borrowed from
  the minor key, or as leading up when the chord is diminished: `B` in A flat
  is `Eb` in C.
- Without a key the page of `{transpose}` decides: sharps up, flats down.
- A bass is named from the root of its chord, so a third stays a third.
- No chord gets a double accidental. `E#` and `B#` are only the root of a
  diminished chord or a bass.
- An `AccidentalPreference` from the caller wins and is taken literally.
- `forceCommonKeys` is about the key, as in the reference. The chords follow.
- Nothing is renamed when nothing moves and the caller asks for nothing.

`KeyName` reads and names keys, `Spelling` names the notes of one
transposition. Both are internal to `lib/src/chord/`.

## Consequences

- The names differ from the reference on purpose. The differences are in
  `doc/reference/non-spec-extensions.md`.
- `Chord.transpose` needs the key to do this, so it takes an optional `key`.
  `Song.transposed` passes the key that is in effect at each line.
- The expected names in `test/chord/chord_spelling_test.dart` are written by
  hand from music theory. Do not generate them with the library.
