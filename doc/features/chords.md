# Chords

Facts per the [ChordPro chord reference][cp_chords].

- Letter roots `A`–`G`, Nashville `1`–`7`, Roman `I`–`VII`.
- Sharps and flats: `#`, `b`. Dutch names: `Cis`, `Es`, `Bes`.
- Slash bass, also without a chord above it: `/B`.
- Minor variants: `m`, `mi`, `min`, `-`.
- Major qualifier `maj` and the spec alternate `^`.
- Diminished `dim` / `0`, half-diminished `h`.
- Augmented `aug` and the spec alternate `+`.
- `sus`, `sus2`, `sus4`, `add`.
- Emergency-bracket recovery (ChordPro 6.020/6.080): `[ ]+` and `[|]` parse as annotations; empty `[]` is a zero-width placeholder.

Non-spec chord spellings the parser also accepts are listed under [non-spec extensions](../reference/non-spec-extensions.md).

## Chords and words

A bracket is a chord when every word after the root belongs to a chord name. Anything else is text:

```dart
Chord.tryParse('C7sus4'); // a chord
Chord.tryParse('Chorus'); // null
Chord.tryParse('D.C.'); // null
```

A bracketed word gives a `ChordToken` whose `chord` is `null`. Its text is in `raw`, and it does not change when the song is transposed. It is reported as `DiagnosticCode.unknownChord`; write `[*Chorus]` for a text.

## Brackets with more than a chord

`chords` lists every chord in a bracket, and `raw` keeps the text around them:

```dart
final song = ChordPro.parseSong('[<b>(C)</b>] [G - D7] [Am riff]');
final brackets = song.sections.first.lines.first.tokens.whereType<ChordToken>();
brackets.map((bracket) => bracket.chords); // (C), (G, D7), (Am)
```

`chord` is the only chord of the bracket, or `null` when there are more.

Next to another word, a chord counts only when it cannot be a word or the name of a part. `[C stop]`, `[A tempo]` and `[Teil A/B]` have no chord. Neither has `[Verse A: Am F]`: the `A` may be a label, so the whole bracket stays as written. Words in parentheses are free: `[C (stop)]` has one. A bracket with a part that looks like a chord and cannot be read, such as `[Am/F#G]`, has none, so that a transposition never moves half of it.

## Chords in comments

The `tokens` of a comment line hold its text and its chords, and `comment` is the whole text:

```dart
final line = ChordPro.parseSong('{comment: Intro [C]}').sections.first.lines.first;
line.comment; // Intro [C]
line.tokens; // TextToken(Intro ), ChordToken(C)
```

## A bass without a chord

`[/B]` has an empty `root`:

```dart
final chord = Chord.tryParse('/B')!;
chord.isRootless; // true
chord.bass?.root; // B
```

## German songs

`B` always means B natural, as in the common notation of ChordPro. A German song writes B flat as `B` and B natural as `H`. Rewrite both before parsing:

```dart
/// Turns the German B and H into Bb and B.
String fromGerman(String line) => line.replaceAllMapped(
      RegExp(r'(\[|\{(?:meta[:\s]\s*)?key[:\s]\s*\[?)([^\]}]+)'),
      (match) => match[1] == '[' && Chord.tryParse(match[2]!) == null
          ? match[0]!
          : match[1]! +
              match[2]!.replaceAllMapped(
                RegExp('(^|/)(?:H|B(?!es|[b♭#♯]))'),
                (note) => '${note[1]}${note[0]!.endsWith('H') ? 'B' : 'Bb'}',
              ),
    );

final song = ChordPro.parseSong(source, preprocessors: [fromGerman]);
```

A preprocessor sees one line and does not know that it stands in a grid. So this one leaves the cells of a `{start_of_grid}` alone: `| B . H7 |` still has a B natural and no B flat. Write `Bb` and `B` there.

[cp_chords]: https://www.chordpro.org/chordpro/chordpro-chords/
