import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

/// The grid lines of [song], in source order.
List<Line> _lines(Song song) => [
      for (final section in song.sections)
        ...section.lines.where((line) => line.grid != null),
    ];

/// The text of each grid line of [song].
List<String?> _texts(Song song) =>
    [for (final line in _lines(song)) line.verbatim];

/// A grid in C with [lines], moved by [semitones].
Song _moved(String lines, int semitones) =>
    ChordPro.parseSong('{key: C}\n{sog}\n$lines\n{eog}').transposed(semitones);

/// The text of the one grid [line] after a transposition.
String? _movedText(String line, int semitones) =>
    _texts(_moved(line, semitones)).single;

/// The names in the cells of [line], which show what stands there.
List<String> _names(Line line) => [
      for (final cell in line.grid!.tokens.whereType<GridCell>())
        for (final part in cell.parts.whereType<GridChord>()) part.text,
    ];

List<Chord> _cellChords(Line line) => [
      for (final cell in line.grid!.tokens.whereType<GridCell>())
        for (final part in cell.parts.whereType<GridChord>()) ...part.chords,
    ];

List<Chord> _marginChords(Line line) => [
      ...line.grid!.leftMargin,
      ...line.grid!.rightMargin,
    ].whereType<ChordToken>().expand((token) => token.chords).toList();

void main() {
  // What moves was checked with the reference implementation 6.111.1.
  group('Song.transposed moves in a grid', () {
    test('the chords of the cells and the text of the line', () {
      final line = _lines(_moved('| C . G . |', 2)).single;
      expect(line.verbatim, equals('| D . A . |'));
      expect(_names(line), equals(['D', 'A']));
      expect(
        _cellChords(line),
        equals([Chord.tryParse('D'), Chord.tryParse('A')]),
      );
    });

    test('every chord of a cell and its bass', () {
      expect(
        _movedText('|: C~Am7 . | G/B~.~F / | % . :|2> [C] |.', 2),
        equals('|: D~Bm7 . | A/C#~.~G / | % . :|2> [D] |.'),
      );
    });

    test('a chord in parentheses or in markup', () {
      final line = _lines(
        _moved('| (C) <b>G</b> [(F)] <span color="red">Am</span> |', 2),
      ).single;
      expect(
        line.verbatim,
        equals('| (D) <b>A</b> [(G)] <span color="red">Bm</span> |'),
      );
      expect(
        _names(line),
        equals(['(D)', '<b>A</b>', '(G)', '<span color="red">Bm</span>']),
      );
    });

    test('the chords of the margins', () {
      final line = _lines(
        _moved(r'  Intro \[A\] [C] and [G C]  | C . | [F] x2 [Am]', 1),
      ).single;
      expect(
        line.verbatim,
        equals(r'  Intro \[A\] [Db] and [Ab Db]  | Db . | [Gb] x2 [Bbm]'),
      );
      expect(
        _marginChords(line).map((chord) => chord.raw),
        equals(['Db', 'Ab', 'Db', 'Gb', 'Bbm']),
      );
    });

    test('the chords of a strum line but not its arrows', () {
      expect(
        _movedText('|s d~C . up+ | dn G |', 2),
        equals('|s d~D . up+ | dn A |'),
      );
    });

    test('no text and no word', () {
      const line = 'A Coda | *C . Foo . | N.C. . x4 . | A [*G]';
      expect(_movedText(line, 2), equals(line));
    });

    test('the lines after a directive', () {
      final song = _moved('| C . |\n{comment: Then [G]}\n| F . |', 2);
      expect(_texts(song), equals(['| D . |', '| G . |']));
    });

    test('a song that was moved before', () {
      const text = 'A [C] | C C~F (C) | C | [C] C [C]';
      final up = _moved(text, 1);
      expect(
        _texts(up),
        equals(['A [Db] | Db Db~Gb (Db) | Db | [Db] C [Db]']),
      );
      expect(_texts(up.transposed(1)), equals(_texts(_moved(text, 2))));
      expect(_texts(up.transposed(-1)), equals([text]));
      expect(up.transposed(1).sections, equals(_moved(text, 2).sections));
    });

    test('chords in alternate brackets', () {
      final song = ChordPro.parseSong(
        '{key: C}\n{sog}\n«C» or «G» | «C» G | «F»\n{eog}',
        altBrackets: '«»',
      );
      expect(
        _texts(song.transposed(1).transposed(1)),
        equals(['«D» or «A» | «D» A | «G»']),
      );
    });

    test('nothing else of the section', () {
      final song = ChordPro.parseSong('{sog: 2x3 Solo}\n| C . . |\n{eog}');
      final before = song.sections.single;
      final after = song.transposed(2).sections.single;
      expect(after.gridShape, equals(before.gridShape));
      expect(after.label, equals('Solo'));
      expect(after.lines.single.span, equals(before.lines.single.span));
      expect(after.lines.single.kind, equals(LineKind.verbatim));
    });

    test('no text that does not belong to the grid', () {
      Song song(String text) => Song(
            metadata: const Metadata(),
            sections: [
              Section(
                kind: SectionKind.grid,
                span: const SourceSpan(line: 1, column: 1, length: 1),
                lines: [
                  Line.verbatim(
                    verbatim: text,
                    grid: parseGridLine(
                      const RawLine(number: 1, text: '[C] | C C~G | [C]'),
                    ),
                    span: const SourceSpan(line: 1, column: 1, length: 1),
                  ),
                ],
              ),
            ],
          );
      for (final text in ['', '[C]', '[C] | C', '[C] | C C | [C]', '| C |']) {
        final line = _lines(song(text).transposed(2)).single;
        expect(line.verbatim, equals(text));
        expect(_names(line), equals(['D', 'D', 'A']));
      }
    });
  });

  group('Song.resolved moves in a grid', () {
    test('each line by the {transpose} before it', () {
      final played = ChordPro.parseSong('''
{key: C}
{sog}
[C] | C . |
{transpose: 2}
[C] | C . |
{eog}
''').resolved();
      expect(_texts(played), equals(['[C] | C . |', '[D] | D . |']));
      expect(played.resolved(), equals(played));
    });

    test('the key as the first chord of the grid has it', () {
      List<String> keys(String grid) =>
          ChordPro.parseSong('{key: C}\n{sog}\n$grid\n{eog}')
              .resolved()
              .metadata
              .keys;

      expect(keys('| C |\n{transpose: 2}\n| C |'), equals(['C']));
      expect(keys('[C] | . |\n{transpose: 2}\n| C |'), equals(['C']));
      expect(keys('| . / |\n{transpose: 2}\n| C |'), equals(['D']));
    });
  });

  test('Song.recalledChorus repeats no grid that cuts the chorus off', () {
    // A grid ends the chorus that it stands in (Song.pm:1065).
    final song = ChordPro.parseSong('''
{key: C}
{soc}
[C]la
{sog}
| C |
{eog}
{transpose: 2}
{chorus}
''').resolved();
    final line = song.recalledChorus(song.sections.last)!.lines.single;
    expect(line.grid, isNull);
    expect((line.tokens.first as ChordToken).raw, equals('D'));
    expect(_texts(song), equals(['| C |']));
  });
}
