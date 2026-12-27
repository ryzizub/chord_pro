import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

/// The shape of every grid of [source], as `left+measures x beats+right`.
List<String?> shapes(String source) => [
      for (final section in ChordPro.parseSong(source).sections)
        if (section.gridShape case final shape?)
          '${shape.leftMargin}+${shape.measures}x${shape.beats}'
              '+${shape.rightMargin}'
        else
          null,
    ];

String grid(String start) => '$start\n| C |\n{eog}\n';

void main() {
  // https://www.chordpro.org/chordpro/directives-env_grid/
  group('the body of a grid', () {
    test('has the cells next to the text', () {
      final line = ChordPro.parseSong('{sog}\nA  | C . |\n{eog}')
          .sections
          .single
          .lines
          .single;
      expect(line.kind, LineKind.verbatim);
      expect(line.verbatim, 'A  | C . |');
      expect(line.grid?.tokens, hasLength(4));
      expect(line.grid?.leftMargin, hasLength(1));
    });

    test('only a grid has cells', () {
      final sections = ChordPro.parseSong(
        '{sot}\n| C |\n{eot}\n{sov}\n| C |\n{eov}',
      ).sections;
      expect(sections.expand((s) => s.lines).map((l) => l.grid), [null, null]);
      expect(sections.map((s) => s.gridShape), [null, null]);
    });

    test('reads names in notes mode and alternate brackets in a margin', () {
      final song = ChordPro.parseSong(
        '{sog}\n«G»a | d |\n{eog}',
        notesMode: true,
        altBrackets: '«»',
      );
      final line = song.sections.single.lines.single;
      expect(line.verbatim, '«G»a | d |');
      expect(line.grid?.leftMargin.first, isA<ChordToken>());
      final cell = line.grid!.tokens[1] as GridCell;
      expect((cell.parts.single as GridChord).chord, isNotNull);
    });

    test('directives in it work', () {
      final result = ChordPro.parse('''
{sog}
| C |
{c: twice}
{key: D}
{textcolour: red}
{define: Zz frets 0 0 0 0 0 0}
| D |
{eog}
''');
      final song = result.songs.single;
      final lines = song.sections.single.lines;
      expect(
        lines.map((l) => l.kind),
        [LineKind.verbatim, LineKind.comment, LineKind.verbatim],
      );
      expect(lines[1].comment, 'twice');
      expect(song.metadata.keys, ['D']);
      expect(song.formatting.forTarget('text').colour, 'red');
      expect(song.chordDefinitions.single.name, 'Zz');
      expect(song.directives, hasLength(6));
      expect(result.diagnostics, isEmpty);
    });

    test('another section starts after it', () {
      final result = ChordPro.parse('{sog}\n| C |\n{sov}\nx\n{eov}');
      expect(
        result.songs.single.sections.map((s) => s.kind),
        [SectionKind.grid, SectionKind.verse],
      );
      expect(
        result.diagnostics.map((d) => d.code),
        [DiagnosticCode.nestedSection],
      );
    });

    test('directives in a hidden grid do not apply', () {
      final song = ChordPro.parseSong(
        '{sog-piano: 5x5}\n| C |\n{key: D}\n{c: x}\n{eog}\n{sog}\n| C |\n{eog}',
      );
      expect(song.metadata.keys, isEmpty);
      expect(song.sections.first.isSelectorSuppressed, isTrue);
      expect(song.sections.first.lines.single.grid, isNotNull);
      expect(song.directives.map((d) => d.name), contains('key'));
      // Nor does its shape count as that of the preceding grid.
      expect(song.sections.last.gridShape, GridShape.standard);
    });
  });

  group('the shape of a grid', () {
    test('has no margins and one beat when it does not name them', () {
      expect(shapes(grid('{sog: 16}')), ['0+16x1+0']);
      expect(shapes(grid('{sog: 4x3}')), ['0+4x3+0']);
      expect(shapes(grid('{sog shape="2+8"}')), ['2+8x1+0']);
      expect(shapes(grid('{sog shape="4x4+2"}')), ['0+4x4+2']);
      // One `+` without beats: the first number is the left margin
      // (Song.pm:1636).
      expect(shapes(grid('{sog shape="8+2"}')), ['8+2x1+0']);
      expect(shapes(grid('{sog shape="1+4x2+4"}')), ['1+4x2+4']);
    });

    test('is that of the preceding grid, or 1+4x4+1', () {
      expect(
        shapes(
          '${grid('{sog}')}${grid('{sog: 2x3}')}${grid('{sog}')}'
          '${grid('{sog label="A"}')}${grid('{sog: Outro}')}',
        ),
        ['1+4x4+1', '0+2x3+0', '0+2x3+0', '0+2x3+0', '0+2x3+0'],
      );
    });

    test('starts again with every song', () {
      final songs =
          ChordPro.parse('${grid('{sog: 2x3}')}{ns}\n${grid('{sog}')}').songs;
      expect(songs.last.sections.single.gridShape, GridShape.standard);
    });

    test('must not be zero', () {
      for (final shape in ['0', '0x4', '4x0']) {
        final result = ChordPro.parse(grid('{sog: $shape}'));
        final section = result.songs.single.sections.single;
        expect(section.gridShape, GridShape.standard, reason: shape);
        expect(section.label, isNull, reason: shape);
        expect(
          result.diagnostics.map((d) => d.code),
          [DiagnosticCode.invalidNumericValue],
          reason: shape,
        );
      }
    });

    test('has its number of cells', () {
      const shape = GridShape(measures: 4, beats: 3);
      expect(shape.cells, 12);
      expect(shape, const GridShape(measures: 4, beats: 3));
      expect(shape, isNot(const GridShape(measures: 3, beats: 4)));
      expect(
        shape.hashCode,
        const GridShape(measures: 4, beats: 3).hashCode,
      );
      expect(GridShape.standard.toString(), 'GridShape(1+4x4+1)');
    });
  });

  group('the label of a grid', () {
    Section section(String start) =>
        ChordPro.parseSong(grid(start)).sections.single;

    test('may follow the shape', () {
      for (final start in [
        '{sog: 4x4 Intro}',
        '{sog: 4x4   Intro }',
        '{sog: 4x4:Intro}',
        '{sog shape="4x4 Intro"}',
      ]) {
        expect(section(start).label, 'Intro', reason: start);
        expect(section(start).gridShape?.measures, 4, reason: start);
      }
      expect(section('{sog: 4x4:}').label, isNull);
    });

    test('may stand alone', () {
      final intro = section('{sog: Intro 2}');
      expect(intro.label, 'Intro 2');
      expect(intro.attributes, isEmpty);
    });

    test(r'starts a new line at `\n` in every form', () {
      for (final start in [
        r'{sog: 4x4 A\nB}',
        r'{sog: A\nB}',
        r'{sog label="A\nB"}',
      ]) {
        expect(section(start).label, 'A\nB', reason: start);
      }
    });

    test('is that of `label` when there is one', () {
      expect(section('{sog shape="4x4 A" label="B"}').label, 'B');
      expect(section('{sog shape="A" label="B"}').label, 'B');
    });

    test('is not an empty `label`', () {
      // An empty label counts as none (Song.pm:1657).
      expect(section('{sog label="" shape="4x4 Solo"}').label, 'Solo');
      expect(section('{sog label="" shape="Solo"}').label, 'Solo');
      expect(section('{sog label=""}').label, isNull);
    });

    test('is all text after a shape without `shape=`', () {
      // "However, in this form you cannot use other properties."
      expect(section('{sog: 4x4 label="B"}').label, 'label="B"');
    });
  });
}
