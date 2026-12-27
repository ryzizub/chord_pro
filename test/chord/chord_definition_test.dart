import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

void main() {
  group('ChordDefinition parsing', () {
    test('parses a full define directive', () {
      const source =
          '{define: G base-fret 1 frets 3 2 0 0 0 3 fingers 2 1 0 0 0 3}';
      final song = ChordPro.parseSong(source);
      expect(song.chordDefinitions, hasLength(1));
      final def = song.chordDefinitions.single;
      expect(def.name, 'G');
      expect(def.baseFret, 1);
      expect(def.frets, [3, 2, 0, 0, 0, 3]);
      expect(def.fingers, [2, 1, 0, 0, 0, 3]);
    });

    test('records muted strings as null', () {
      const source = '{define: D frets x x 0 2 3 2}';
      final song = ChordPro.parseSong(source);
      expect(song.chordDefinitions.single.frets, [null, null, 0, 2, 3, 2]);
    });

    test('emits a diagnostic for an empty define', () {
      final result = ChordPro.parse('{define:}');
      expect(result.songs.single.chordDefinitions, isEmpty);
    });

    test('a colon separates words like a space', () {
      for (final source in [
        '{define: A5: base-fret 3 frets 0 0 0 0 0 0}',
        '{define: A5:base-fret:3 frets: 0 0 0 0 0 0}',
      ]) {
        final def = ChordPro.parseSong(source).chordDefinitions.single;
        expect(def.name, 'A5');
        expect(def.baseFret, 3);
        expect(def.frets, hasLength(6));
      }
    });

    test('quotes and backslashes in a value', () {
      // The expected values are those of the reference implementation.
      const formats = {
        r'"a \"b\" \%{root}"': 'a "b" %{root}',
        r"'it\'s'": r"it\'s",
        r"'a \\ b'": r'a \\ b',
        r'"a \\ b"': r'a \ b',
        r'a\ b': 'a b',
        '''a"b c"d'e f' ''': 'ab cde f',
        '"a:b"': 'a:b',
        '""': '',
        '"a': '"a',
      };
      for (final MapEntry(key: written, value: format) in formats.entries) {
        final song = ChordPro.parseSong('{define: A format $written}');
        expect(
          song.chordDefinitions.single.format,
          format,
          reason: written,
        );
      }
    });

    test('quotes and backslashes in the name', () {
      String nameOf(String name) => ChordPro.parseSong('{define: $name copy A}')
          .chordDefinitions
          .single
          .name;

      expect(nameOf("D'"), "D'");
      expect(nameOf('"D 2"'), 'D 2');
      expect(nameOf(r'H\:x'), 'H:x');
    });

    test('an invalid definition is reported and left out', () {
      for (final body in [
        'D5 frets 0 0 0 0 0 0 nonsense',
        'D5 nonsense',
        'D5 frets',
        'D5 frets 0 0 0 0 0 0 fingers 1 2',
        'D5 copy Am fingers',
        'D5 keys',
        'D5 keys 0 4 z',
        'D5 base-fret x',
        'D5 base-fret 99999999999999999999',
        'D5 keys 99999999999999999999',
        'D5 frets 99999999999999999999',
        // Only a minus at the start is a sign (Song.pm:2694).
        'D5 frets 1-2 0 2 2 2 0',
        'D5 frets 0 0 0 0 0 1-2',
        'D5 frets 1- 0 2 2 2 0',
        'D5 frets 0 0 0 0 0 1-',
        'D5 frets --1 0 2 2 2 0',
        'D5 frets +1 0 2 2 2 0',
        'D5 fingers 99999999999999999999',
        'D5 base-fret',
        'D5 copy',
        'D5 display',
        'D5 frets 0 0 0 0 0 0 diagram',
        '[D5] frets 0 0 0 0 0 0',
      ]) {
        final result = ChordPro.parse('{define: $body}');
        expect(result.songs.single.chordDefinitions, isEmpty, reason: body);
        expect(
          result.diagnostics.map((d) => d.code),
          [DiagnosticCode.malformedChordDefinition],
          reason: body,
        );
        expect(result.songs.single.directives, hasLength(1), reason: body);
      }
    });

    test('base-fret 0 is 1', () {
      final song = ChordPro.parseSong('{define: C base-fret 0 frets 0 1 0 2}');
      expect(song.chordDefinitions.single.baseFret, 1);
    });

    test('a fret with a minus is a string that does not sound', () {
      final song = ChordPro.parseSong(
        '{define: A frets -1 -12 - -0 x N 0 fingers - 1 2 3 4 5 6}',
      );
      expect(
        song.chordDefinitions.single.frets,
        [null, null, null, null, null, null, 0],
      );
    });

    test('base-fret and keys have no upper limit', () {
      // The page names none, and "keys that would exceed the diagram are
      // silently wrapped".
      final result = ChordPro.parse(
        '{define: C base-fret 25 frets 0 1 0 2}\n{define: D keys 0 4 24}',
      );
      final definitions = result.songs.single.chordDefinitions;
      expect(definitions.first.baseFret, 25);
      expect(definitions.last.keys, [0, 4, 24]);
      expect(result.diagnostics, isEmpty);
    });

    test('the last repeat of an attribute wins', () {
      final song =
          ChordPro.parseSong('{define: C frets 0 0 0 0 frets 1 1 1 1}');
      expect(song.chordDefinitions.single.frets, [1, 1, 1, 1]);
    });

    test('the number of frets is the number of strings', () {
      final result = ChordPro.parse(
        '{define: C frets 0 0 0 3 fingers 0 0 0 3}\n'
        '{define: X copy Am fingers 1 2 3 4 5 6}',
      );
      expect(result.songs.single.chordDefinitions, hasLength(2));
      expect(result.diagnostics, isEmpty);
    });
  });

  group('Selector-aware metadata', () {
    test('skips selector-tagged titles by default', () {
      const source = '{title: Plain}\n{title-guitar: Fancy}';
      final song = ChordPro.parseSong(source);
      expect(song.metadata.titles, ['Plain']);
    });

    test('includes positive-selector titles when selector is active', () {
      const source = '{title: Plain}\n{title-guitar: Fancy}';
      final song = ChordPro.parseSong(source, selectors: {'guitar'});
      expect(song.metadata.titles, ['Plain', 'Fancy']);
    });

    test('skips negative-selector titles when selector is active', () {
      const source = '{title: Plain}\n{title-!guitar: For Others}';
      final song = ChordPro.parseSong(source, selectors: {'guitar'});
      expect(song.metadata.titles, ['Plain']);
    });

    test('keeps negative-selector titles when selector is inactive', () {
      const source = '{title: Plain}\n{title-!guitar: For Others}';
      final song = ChordPro.parseSong(source);
      expect(song.metadata.titles, ['Plain', 'For Others']);
    });

    test('legacy {name+selector} form is treated as negation', () {
      const source = '{title: Plain}\n{title+guitar: For Others}';
      final guitar = ChordPro.parseSong(source, selectors: {'guitar'});
      expect(guitar.metadata.titles, ['Plain']);
      final piano = ChordPro.parseSong(source);
      expect(piano.metadata.titles, ['Plain', 'For Others']);
    });

    test('selector matching is case-insensitive', () {
      const source = '{title: Plain}\n{title-Guitar: Fancy}';
      final song = ChordPro.parseSong(source, selectors: {'GUITAR'});
      expect(song.metadata.titles, ['Plain', 'Fancy']);
    });
  });

  group('Selector-aware formatting', () {
    test('skips selector-tagged formatting by default', () {
      const source = '{textcolour: black}\n{textcolour-print: gray}';
      final song = ChordPro.parseSong(source);
      expect(song.formatting.forTarget('text').colour, 'black');
    });

    test('applies positive-selector formatting when selector is active', () {
      const source = '{textcolour: black}\n{textcolour-print: gray}';
      final song = ChordPro.parseSong(source, selectors: {'print'});
      expect(song.formatting.forTarget('text').colour, 'gray');
    });

    test('skips negative-selector formatting when selector is active', () {
      const source = '{chordfont: Sans}\n{chordfont-!print: Mono}';
      final song = ChordPro.parseSong(source, selectors: {'print'});
      expect(song.formatting.forTarget('chord').font, 'Sans');
    });

    test('spec postfix `!` form on formatting works too', () {
      const source = '{chordfont: Sans}\n{chordfont-print!: Mono}';
      // print is inactive, so the `-print!` (negation) directive applies.
      final song = ChordPro.parseSong(source);
      expect(song.formatting.forTarget('chord').font, 'Mono');
    });
  });

  group('Selector-aware sections, comments, images, and breaks', () {
    test('section start with inactive selector skips entire section body', () {
      const source = '''
[G]before
{start_of_verse-soprano}
[A]inside that should be hidden
{comment: also hidden}
{end_of_verse}
[D]after
''';
      final song = ChordPro.parseSong(source);
      // No selectors active, so the `-soprano` section is gated out of
      // what a renderer outputs — but its body is kept, flagged, in
      // source order between the two loose runs (issue #36).
      expect(
        song.sections.map((s) => s.isSelectorSuppressed),
        [false, true, false],
      );
      final active = song.activeSections.toList();
      expect(active, hasLength(2));
      final lines = [for (final s in active) ...s.lines];
      expect(lines, hasLength(2));
      expect(lines.first.kind, LineKind.structured);
      expect(lines.last.kind, LineKind.structured);
      // The suppressed body line is reachable; the `{comment}` inside the
      // range stays in the directive stream rather than becoming a line.
      final suppressed = song.sections[1];
      expect(suppressed.kind, SectionKind.verse);
      expect(suppressed.lines, hasLength(1));
      expect(
        suppressed.lines.single.tokens.whereType<TextToken>().single.text,
        'inside that should be hidden',
      );
      expect(song.directives.map((d) => d.name), contains('comment'));
    });

    test('section start with active positive selector keeps body', () {
      const source = '''
{start_of_verse-soprano}
[A]inside
{end_of_verse}
''';
      final song = ChordPro.parseSong(source, selectors: {'soprano'});
      expect(song.sections.single.kind, SectionKind.verse);
      expect(song.sections.single.lines, hasLength(1));
    });

    test('section start with postfix `!` keeps body when selector inactive',
        () {
      const source = '''
{start_of_verse-soprano!}
[A]for everyone else
{end_of_verse}
''';
      final song = ChordPro.parseSong(source);
      expect(song.sections.single.kind, SectionKind.verse);
    });

    test('comment with inactive selector emits nothing in flow', () {
      const source = '''
{start_of_verse}
[G]hi
{comment-print: only when printing}
[D]bye
{end_of_verse}
''';
      final song = ChordPro.parseSong(source);
      final lines = song.sections.single.lines;
      expect(lines.map((l) => l.kind).toList(), [
        LineKind.structured,
        LineKind.structured,
      ]);
    });

    test('chord recall with inactive selector emits no recall section', () {
      const source = '{chorus-soprano}';
      final song = ChordPro.parseSong(source);
      expect(song.sections, isEmpty);
    });

    test('chord define with inactive selector is suppressed', () {
      const source = '''
{define-guitar: Am base-fret 1 frets x 0 2 2 1 0}
{define-ukulele: Am base-fret 1 frets 2 0 0 0}
''';
      final guitar = ChordPro.parseSong(source, selectors: {'guitar'});
      expect(guitar.chordDefinitions, hasLength(1));
      expect(guitar.chordDefinitions.single.frets, [null, 0, 2, 2, 1, 0]);

      final ukulele = ChordPro.parseSong(source, selectors: {'ukulele'});
      expect(ukulele.chordDefinitions, hasLength(1));
      expect(ukulele.chordDefinitions.single.frets, [2, 0, 0, 0]);
    });
  });
}
