# Transpose and conditional selectors

Shift every chord by N semitones:

```dart
final upTwo = ChordPro.parseSong(source).transposed(2);
```

`transposed` normalises chord spelling as well as pitch: every letter chord comes back spelled according to `accidentals` (sharps by default). That makes a zero-step call the way to respell a song without moving it:

```dart
final inFlats = song.transposed(0, accidentals: AccidentalPreference.flats);
```

A bracket that is no chord, such as `[Chorus]` or `[D.C.]`, stays as written.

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
