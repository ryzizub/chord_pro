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

Chords in comments, in markup and in `{define: [C]}` move too. A bracket that is no chord, such as `[Chorus]` or `[D.C.]`, stays as written.

Nashville and Roman chords already abstract over key, so they pass through unchanged. Chords inside verbatim bodies — `tab`, `grid`, `abc` and the other delegated environments — are not transposed; see [known limitations](../reference/limitations.md).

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

The chords themselves stay as written: `{transpose}` is not applied to them. `pitchAt` also takes the `span` of a section, such as a chorus recall.

## Conditional selectors

Activate conditional directives like `{title-guitar: …}` / `{title-guitar!: …}` by passing a selector set:

```dart
final guitar = ChordPro.parseSong(source, selectors: {'guitar'});
```

The selector set gates metadata, formatting, sections, comments, images, layout breaks, chord recalls, and `{define}` / `{chord}` definitions. Matching is case-insensitive.

See also: [supported selector forms](../features/selectors.md).
