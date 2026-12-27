import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

void main() {
  group('section start label="..." attribute (Song.pm:1382)', () {
    test('verse with label= attribute', () {
      const src = '{start_of_verse: label="Verse 1"}\nLine\n{end_of_verse}';
      final song = ChordPro.parseSong(src);
      expect(song.sections.single.label, 'Verse 1');
    });

    test('verse with no-colon label= attribute', () {
      const src = '{start_of_verse label="Verse 1"}\nLine\n{end_of_verse}';
      expect(ChordPro.parseSong(src).sections.single.label, 'Verse 1');
    });

    test('legacy bare value still works', () {
      const src = '{start_of_verse: Verse 1}\nLine\n{end_of_verse}';
      expect(ChordPro.parseSong(src).sections.single.label, 'Verse 1');
    });

    test('a label that contains key=value is one label', () {
      const src = '{sov: Verse 1 of x=2}\nLine\n{eov}\n'
          '{chorus: Final x=2}';
      final sections = ChordPro.parseSong(src).sections;
      expect(
        sections.map((s) => s.label),
        ['Verse 1 of x=2', 'Final x=2'],
      );
      expect(sections.map((s) => s.attributes), everyElement(isEmpty));
    });

    test(r'`\n` starts a new line in every form of a label', () {
      const src = r'''
{sov: label="Verse 1\nAll"}
Line
{eov}
{sov: Verse 1\nAll}
Line
{eov}
{sov: label=Verse\nAll}
Line
{eov}
{chorus: Final\nAll}
''';
      expect(
        ChordPro.parseSong(src).sections.map((s) => s.label),
        ['Verse 1\nAll', 'Verse 1\nAll', 'Verse\nAll', 'Final\nAll'],
      );
    });

    test('chorus with label and extra attrs surfaces in attributes map', () {
      const src =
          '{start_of_chorus: label="Final" foo=bar}\nL\n{end_of_chorus}';
      final s = ChordPro.parseSong(src).sections.single;
      expect(s.label, 'Final');
      expect(s.attributes['foo'], 'bar');
    });

    test('all section kinds accept label= attr', () {
      for (final kind in [
        'verse',
        'chorus',
        'bridge',
        'tab',
        'grid',
        'abc',
        'ly',
        'svg',
        'textblock',
      ]) {
        final src = '{start_of_$kind: label="X"}\n{end_of_$kind}';
        expect(
          ChordPro.parseSong(src).sections.single.label,
          'X',
          reason: 'kind=$kind',
        );
      }
    });
  });
}
