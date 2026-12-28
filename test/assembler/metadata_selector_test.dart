import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

/// The comments that [source] shows.
List<String?> comments(String source, {bool autosplit = true}) => [
      for (final section in ChordPro.parseSong(
        source,
        metadataAutosplit: autosplit,
      ).activeSections)
        for (final line in section.lines)
          if (line.isComment) line.comment,
    ];

void main() {
  // "Finally, it will try it as a meta item, selection will succeed if this
  // item exists and has a 'true' value (i.e., not empty, zero, `false` or
  // `null`)."
  // https://www.chordpro.org/chordpro/chordpro-directives/
  group('a selector that names a metadata item', () {
    test('sees the items declared before it', () {
      expect(
        comments('{c-artist: a}\n{artist: X}\n{c-artist: b}\n{c-Artist: c}'),
        ['b', 'c'],
      );
      expect(
        comments('{c-artist!: a}\n{artist: X}\n{c-artist!: b}'),
        ['a'],
      );
    });

    test('takes every kind of item', () {
      const source = '''
{t: T}
{c-title: title}
{c-t: short form}
{st: S}
{c-subtitle: subtitle}
{key: [C]}
{c-key: key}
{tag: x}
{c-tag: tag}
{sorttitle: z}
{c-sorttitle: sorttitle}
{duration: 4:28}
{c-duration: duration}
{meta: artist A}
{c-artist: artist}
{meta: Mood happy}
{c-mood: mood}
''';
      expect(comments(source), [
        'title',
        'subtitle',
        'key',
        'tag',
        'sorttitle',
        'duration',
        'artist',
        'mood',
      ]);
    });

    test('needs a true value', () {
      for (final value in ['0', 'false', 'null', 'No', 'none', 'off', '']) {
        expect(comments('{artist: $value}\n{c-artist: a}'), isEmpty);
        expect(comments('{artist: $value}\n{c-artist!: a}'), ['a']);
      }
    });

    test('looks at the first value', () {
      expect(comments('{composer: 0; B}\n{c-composer: a}'), isEmpty);
      expect(comments('{composer: A}\n{composer: 0}\n{c-composer: a}'), ['a']);
      expect(
        comments('{composer: 0; B}\n{c-composer: a}', autosplit: false),
        ['a'],
      );
    });

    test('takes the last {capo}, of which a song has one', () {
      expect(comments('{capo: 0}\n{c-capo: a}'), isEmpty);
      expect(comments('{capo: 0}\n{capo: 2}\n{c-capo: a}'), ['a']);
      expect(comments('{capo: 2}\n{capo: 0}\n{c-capo: a}'), isEmpty);
    });

    test('ignores directives that are no metadata', () {
      const source = '''
{transpose: 2}
{c-transpose: a}
{columns: 2}
{c-columns: b}
{textfont: x}
{c-textfont: c}
{c: x}
{c-comment: d}
{meta: instrument x}
{c-instrument: e}
''';
      expect(comments(source), ['x']);
    });

    test('ignores an item that was not selected', () {
      expect(comments('{lyricist-piano: L}\n{c-lyricist: a}'), isEmpty);
      expect(
        comments('{sov-piano}\n{lyricist: L}\n{eov}\n{c-lyricist: a}'),
        isEmpty,
      );
      expect(
        comments('{artist: X}\n{lyricist-artist: L}\n{c-lyricist: a}'),
        ['a'],
      );
    });

    test('starts again with every song', () {
      final songs =
          ChordPro.parse('{artist: X}\nx\n{ns}\n{c-artist: a}\ny').songs;
      expect(songs.last.sections.single.lines, hasLength(1));
    });

    test('gates sections, settings, metadata and formatting', () {
      const source = '''
{artist: X}
{sov-artist}
shown
{key: C}
{eov}
{soc-artist!}
hidden
{key: D}
{eoc}
{year-artist: 1990}
{textcolour-artist: red}
{textsize-artist!: 9}
{titles-artist: left}
{diagrams-artist: off}
{define-artist: Zz frets 1 1 1 1 1 1}
''';
      final song = ChordPro.parseSong(source);
      expect(
        song.sections.map((s) => s.isSelectorSuppressed),
        [false, true],
      );
      expect(song.metadata.keys, ['C']);
      expect(song.metadata.year, 1990);
      expect(
        song.formatting.forTarget('text'),
        const FormattingProps(colour: 'red'),
      );
      expect(song.titlesAlignment, TitlesAlignment.left);
      expect(song.diagrams?.enabled, isFalse);
      expect(song.chordDefinitions.single.name, 'Zz');
    });

    test('still takes the selectors of the caller', () {
      final song = ChordPro.parseSong(
        '{c-guitar: a}\n{c-piano: b}',
        selectors: {'guitar'},
      );
      expect(song.sections.single.lines.single.comment, 'a');
    });
  });
}
