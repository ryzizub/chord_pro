import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

/// The names of the chords on every line of [source].
List<List<String>> diagrams(String source) => [
      for (final section in ChordPro.parseSong(source).sections)
        for (final line in section.lines)
          [for (final chord in line.chordDiagrams) chord.name],
    ];

void main() {
  group('{chord}', () {
    test('is a line in the song and no definition', () {
      final song = ChordPro.parseSong(
        'one\n{chord: A base-fret 1 frets x 0 2 2 2 0}\ntwo',
      );
      expect(song.chordDefinitions, isEmpty);
      final lines = song.sections.single.lines;
      expect(lines.map((l) => l.kind), [
        LineKind.structured,
        LineKind.chordDiagrams,
        LineKind.structured,
      ]);
      expect(lines[1].isChordDiagrams, isTrue);
      expect(lines[1].span.line, 2);
      final chord = lines[1].chordDiagrams.single;
      expect(chord.name, 'A');
      expect(chord.baseFret, 1);
      expect(chord.frets, [null, 0, 2, 2, 2, 0]);
    });

    test('directives that follow each other share a line', () {
      expect(
        diagrams('{chord: A}\n{chord: [B]}\na\n{chord: C}\n\n{chord: D}'),
        [
          ['A', 'B'],
          <String>[],
          ['C'],
          <String>[],
          ['D'],
        ],
      );
    });

    test('stands in the open section', () {
      final sections =
          ChordPro.parseSong('{chord: A}\n{sov}\n{chord: B}\n{eov}').sections;
      expect(
        sections.map((s) => s.kind),
        [SectionKind.loose, SectionKind.verse],
      );
      expect(sections.last.lines.single.chordDiagrams.single.name, 'B');
    });

    test('adds nothing when it is invalid or not selected', () {
      expect(ChordPro.parseSong('{chord: A nonsense}').sections, isEmpty);
      expect(ChordPro.parseSong('{chord-ukulele: A}').sections, isEmpty);
    });
  });
}
