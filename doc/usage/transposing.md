# Transpose and conditional selectors

Shift every chord by N semitones:

```dart
final upTwo = ChordPro.parseSong(source).transposed(2);
```

The new names follow the `{key}` of the song:

```dart
final song = ChordPro.parseSong('{key: C}\n[C]One [Eb]two [E/G#]three');
song.transposed(5); // key F: F, Ab, A/C#
song.transposed(7); // key G: G, Bb, B/D#
```

Without a `{key}`, chords get sharps on the way up and flats on the way down.

Ask for sharps or flats to get them everywhere, also without moving the song:

```dart
final inFlats = song.transposed(0, accidentals: AccidentalPreference.flats);
```

A song in an uncommon key can be written in the common one:

```dart
final song = ChordPro.parseSong('{key: D#}\n[D#]One [G#]two');
song.transposed(0, forceCommonKeys: true); // key Eb: Eb, Ab
```

A single chord takes the key as an argument:

```dart
Chord.tryParse('Eb')!.transpose(7, key: 'C'); // Bb
```

Chords in comments, in markup, in grids and in `{define: [C]}` move too. In a grid the text on `Line.verbatim` gets the new names as well, and `| C . G . |` is `| D . A . |` two semitones higher. A bracket that is no chord, such as `[Chorus]` or `[D.C.]`, stays as written.

Nashville and Roman chords already abstract over key, so they pass through unchanged. Chords inside verbatim bodies — `tab`, `abc` and the other delegated environments — are not transposed; see [known limitations](../reference/limitations.md).

## Key, capo and transposition at a line

`{key}`, `{capo}` and `{transpose}` apply from where they stand, and each `{transpose}` adds to the ones before it:

```dart
final song = ChordPro.parseSong('''
{key: C}
{capo: 2}
[C]First line
{transpose: 1}
[C]Second line
''');

final second = song.sections.first.lines.last;
final pitch = song.pitchAt(second.span);
pitch.key; // C
pitch.transposition; // 1
pitch.capo; // 2
pitch.printedKey; // Db, the key of the printed chords
pitch.soundingKey; // Eb, the key that you hear
```

`pitchAt` also takes the `span` of a section, such as a chorus recall.

## The song as it is played

The chords of a parsed song are as written. `resolved` applies each `{transpose}` to the chords after it:

```dart
final song = ChordPro.parseSong('''
{key: C}
{capo: 2}
[C]First line
{transpose: 1}
[C]Second line
''');

song.resolved(); // C, Db
song.resolved(semitones: 2); // D, Eb
song.resolved(decapo: true); // D, Eb: the chords without the capo
```

Nothing is left to apply in the new song. `pitchAt` gives the key as it is played, and resolving it again changes nothing.

The letter of `{transpose: 1s}` or `{transpose: 1f}` asks for sharps or flats. Your own `accidentals` win over it.

A `{chorus}` has no lines. `recalledChorus` gives them at the pitch of the recall:

```dart
final song = ChordPro.parseSong('''
{key: C}
{start_of_chorus}
[C]Sing it
{end_of_chorus}
{transpose: 2}
{chorus}
''');

final played = song.resolved();
for (final section in played.sections) {
  final shown = played.recalledChorus(section) ?? section;
  // The chorus in C, then the chorus in D.
}
```

## Conditional selectors

Activate conditional directives like `{title-guitar: …}` / `{title-guitar!: …}` by passing a selector set:

```dart
final guitar = ChordPro.parseSong(source, selectors: {'guitar'});
```

A selector that names a metadata item, such as `{comment-artist: …}`, is active without it once the song has declared that item.

Selectors gate metadata, formatting, sections, comments, images, layout breaks, chord recalls, and `{define}` / `{chord}` definitions. Matching is case-insensitive.

See also: [supported selector forms](../features/selectors.md).
