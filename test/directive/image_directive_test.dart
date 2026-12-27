import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

void main() {
  const span = SourceSpan(line: 1, column: 1, length: 0);

  group('parseImageDirective', () {
    test('parses src and scale', () {
      final image = parseImageDirective(
        'src="cover.png" scale="50%"',
        span: span,
      )!;
      expect(image.src, 'cover.png');
      expect(image.scale, '50%');
      expect(image.attributes, {'src': 'cover.png', 'scale': '50%'});
    });

    test('accepts unquoted values', () {
      final image = parseImageDirective(
        'src=cover.png width=200 align=center',
        span: span,
      )!;
      expect(image.src, 'cover.png');
      expect(image.width, '200');
      expect(image.align, 'center');
    });

    test('honours single quotes and escapes', () {
      final image = parseImageDirective(
        r"src='a b.png' title='it\'s nice'",
        span: span,
      )!;
      expect(image.src, 'a b.png');
      expect(image.title, "it's nice");
    });

    test('keeps unknown attributes verbatim', () {
      final image = parseImageDirective('src=x.png frob=42', span: span)!;
      expect(image.attributes['frob'], '42');
    });

    test('parses label attribute (added in ChordPro 6.040)', () {
      final image = parseImageDirective(
        'src=cover.png label="My Caption"',
        span: span,
      )!;
      expect(image.src, 'cover.png');
      expect(image.label, 'My Caption');
      // Also present in the raw attributes map.
      expect(image.attributes['label'], 'My Caption');
    });

    test('a first word without `=` is the file name', () {
      ImageDirective parse(String value) =>
          parseImageDirective(value, span: span)!;

      expect(parse('score.png').src, 'score.png');
      expect(parse('"score.png"').attributes, {'src': 'score.png'});
      expect(
        parse('"my pic.png" width=100').attributes,
        {'src': 'my pic.png', 'width': '100'},
      );
      expect(parse("'my pic.png'").src, 'my pic.png');
      expect(
        parse('"https://example.org/a?b=c" scale=50%').attributes,
        {'src': 'https://example.org/a?b=c', 'scale': '50%'},
      );
      expect(
        parse('https://example.org/a?b=c scale=50%').src,
        'https://example.org/a?b=c',
      );
    });

    test('`center` and `border` need no value', () {
      final on = parseImageDirective('x.png center border', span: span)!;
      expect(on.center, '1');
      expect(on.border, '1');
      final off = parseImageDirective('x.png nocenter no-border', span: span)!;
      expect(off.center, '0');
      expect(off.border, '0');
    });

    test('a backslash stays in a file name', () {
      // The path is the example on the page of the directive.
      const path = r'C:\Users\Me\Documents\myimage.png';
      for (final value in ['"$path"', 'src="$path"', path, 'src=$path']) {
        expect(parseImageDirective(value, span: span)!.src, path);
      }
      expect(
        parseImageDirective(r'"C:\new\\a \"b\".png"', span: span)!.src,
        r'C:\new\a "b".png',
      );
    });

    test('returns null for an empty body', () {
      expect(parseImageDirective('', span: span), isNull);
    });
  });

  group('Assembler image lines', () {
    test('emits image lines into sections', () {
      const source = '''
{start_of_verse}
[G]hello
{image: src="cover.png" scale=50%}
[D]world
{end_of_verse}
''';
      final song = ChordPro.parseSong(source);
      final lines = song.sections.single.lines;
      expect(lines.map((l) => l.kind).toList(), [
        LineKind.structured,
        LineKind.image,
        LineKind.structured,
      ]);
      expect(lines[1].image?.src, 'cover.png');
      expect(lines[1].image?.scale, '50%');
    });

    test('warns on empty {image}', () {
      final result = ChordPro.parse('{image:}');
      expect(result.diagnostics, hasLength(1));
      expect(result.songs.single.sections, isEmpty);
    });
  });
}
