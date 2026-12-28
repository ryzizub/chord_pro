import 'dart:io';

import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

void main() {
  group('altBrackets', () {
    test('rewrites the pair in lyric lines', () {
      final song = ChordPro.parseSong('«C»hello «G»world', altBrackets: '«»');
      final chords = song.sections.first.lines.first.tokens
          .whereType<ChordToken>()
          .map((t) => t.raw)
          .toList();
      expect(chords, ['C', 'G']);
    });

    test('leaves directive values alone', () {
      // A song that uses «» as quotation marks in its title must not have
      // them rewritten into brackets.
      final song = ChordPro.parseSong('{title: «Hello»}', altBrackets: '«»');
      expect(song.metadata.titles.single, '«Hello»');
    });

    test('leaves verbatim bodies alone', () {
      final song = ChordPro.parseSong(
        '{start_of_tab}\n«hi»\n{end_of_tab}',
        altBrackets: '«»',
      );
      expect(song.sections.first.lines.first.verbatim, '«hi»');
    });

    test('the real brackets keep working alongside the pair', () {
      final song = ChordPro.parseSong('«C»a [G]b', altBrackets: '«»');
      final chords = song.sections.first.lines.first.tokens
          .whereType<ChordToken>()
          .map((t) => t.raw)
          .toList();
      expect(chords, ['C', 'G']);
    });

    test('rejects a pair that is not exactly two characters', () {
      expect(
        () => ChordPro.parse('x', altBrackets: '«'),
        throwsArgumentError,
      );
      expect(
        () => ChordPro.parse('x', altBrackets: '«»!'),
        throwsArgumentError,
      );
    });
  });

  group('preprocessors', () {
    test('read a German song with the recipe of the chords page', () {
      final song = ChordPro.parseSong(
        '{key: B}\n{meta: key H}\n{key: [Hm]}\n{key: B-Dur}\n'
        '[B]Ein [Hm7]Lied [F/B]in [E/H]B [Bes]und [Bb]H [Bridge]so [*B-Teil]zu',
        preprocessors: [_fromGerman],
      );
      expect(song.metadata.keys, equals(['Bb', 'B', 'Bm', 'Bb-Dur']));
      final tokens = song.sections.single.lines.single.tokens;
      expect(
        [for (final chord in tokens.whereType<ChordToken>()) chord.raw],
        equals(['Bb', 'Bm7', 'F/Bb', 'E/B', 'Bes', 'Bb', 'Bridge']),
      );
      expect(tokens.whereType<AnnotationToken>().single.text, 'B-Teil');
    });
  });

  group('a space before the colon of a directive', () {
    // chordpro-cheat_sheet: "Arguments to directives may be separated by a
    // colon : and/or whitespace."
    const source = '''
{title : My Song}
{subtitle : Sub}
{sorttitle : Song, My}
{artist : Ann; Bob}
{meta : composer Cid}
{key : G}
{key-guitar : A}
{capo : 2}
{tempo : 120}
{time : 3/4}
{year : 1900}
{duration : 3:20}
{tag : folk}
{mood : calm}
{columns : 2}
{titles : center}
{diagrams : off}
{textfont : Serif 12}
{textcolour : red}
{define : Am frets x 0 2 2 1 0}
{chord : Am}
{image : src="a.png" width=100}
{comment : Slow [C]}
{ci : soft}
{highlight : loud}
{start_of_verse : Verse 1}
[G]one {c : inline} [Eb]two
{end_of_verse}
{soc : label="Refrain"}
[C]three
{eoc}
{transpose : 2}
{chorus : Again}
{start_of_solo : Solo}
[D]four
{end_of_solo}
{sog : 1+4x2+1 Intro}
A | C . G . | F . C . |
{eog}
{start_of_abc : label="Tune"}
X:1
{end_of_abc}
{new_song : toc=no}
{t : Two}
''';

    // The same song in the usual form. Every value stands in the same column,
    // so the two results are equal as a whole.
    final usual = source.replaceAll(' : ', ':  ');

    test('reads the song like the usual form', () {
      for (final selectors in [
        const <String>{},
        {'guitar'},
      ]) {
        final result = ChordPro.parse(source, selectors: selectors);
        final expected = ChordPro.parse(usual, selectors: selectors);
        expect(result.diagnostics, isEmpty);
        expect(result.songs, equals(expected.songs));
      }
    });

    test('has no colon in any value', () {
      final song = ChordPro.parse(source).songs.first;
      final metadata = song.metadata;
      expect(metadata.titles, equals(['My Song']));
      expect(metadata.subtitles, equals(['Sub']));
      expect(metadata.artists, equals(['Ann', 'Bob']));
      expect(metadata.composers, equals(['Cid']));
      expect(metadata.keys, equals(['G']));
      expect(metadata.capo, equals(2));
      expect(metadata.year, equals(1900));
      expect(metadata.columns, equals(2));
      expect(metadata.transpose, equals(2));
      expect(
        metadata.other,
        equals({
          'mood': ['calm'],
        }),
      );
      expect(song.formatting.forTarget('text').font, equals('Serif'));
      expect(song.formatting.forTarget('text').colour, equals('red'));
      expect(song.chordDefinitions.single.name, equals('Am'));
      expect(
        song.sections.map((section) => section.label).nonNulls,
        equals(['Verse 1', 'Refrain', 'Again', 'Solo', 'Intro', 'Tune']),
      );
    });

    test('names the chords of a transposition by the key', () {
      final song = ChordPro.parseSong('{key : G}\n[G]a [C]b').transposed(1);
      expect(song.metadata.key, equals('Ab'));
      expect(
        song.sections.single.lines.single.tokens
            .whereType<ChordToken>()
            .map((token) => token.raw),
        equals(['Ab', 'Db']),
      );
    });

    test('applies a {transpose} from its line on', () {
      final song = ChordPro.parseSong('[C]a\n{transpose : 2}\n[C]b').resolved();
      expect(
        [
          for (final line in song.sections.single.lines)
            for (final token in line.tokens.whereType<ChordToken>()) token.raw,
        ],
        equals(['C', 'D']),
      );
    });

    test('ends a text section', () {
      final song = ChordPro.parseSong('{sot}\ne|--3--|\n{eot :}\n[C]after');
      expect(
        song.sections.map((section) => section.kind),
        equals([SectionKind.tab, SectionKind.loose]),
      );
    });
  });

  group('ChordPro.parse', () {
    test('returns a single (empty) song for empty input', () {
      final result = ChordPro.parse('');
      expect(result.songs, hasLength(1));
      expect(result.songs.single.metadata.isEmpty, isTrue);
      expect(result.diagnostics, isEmpty);
    });

    test('splits on {new_song}', () {
      const source = '''
{title: First}
{new_song}
{title: Second}
''';
      final result = ChordPro.parse(source);
      expect(result.songs, hasLength(2));
      expect(result.songs[0].metadata.titles, ['First']);
      expect(result.songs[1].metadata.titles, ['Second']);
    });

    test('splits on {ns} short form', () {
      const source = '{title: A}\n{ns}\n{title: B}';
      final result = ChordPro.parse(source);
      expect(result.songs, hasLength(2));
      expect(result.songs[1].metadata.titles, ['B']);
    });

    test('a {new_song} with no song before it starts no extra song', () {
      final songs = ChordPro.parse('{ns}\n{title: A}\na\n').songs;
      expect(songs.single.metadata.titles, ['A']);
      expect(songs.single.directives.map((d) => d.name), ['ns', 'title']);
    });

    test('repeated {new_song} lines start one song', () {
      final songs = ChordPro.parse('{title: A}\n{ns}\n{ns}\n{title: B}').songs;
      expect(songs.map((s) => s.metadata.titles), [
        ['A'],
        ['B'],
      ]);
    });

    test('a {new_song} at the end of the file starts no extra song', () {
      expect(ChordPro.parse('{title: A}\na\n{ns}\n').songs, hasLength(1));
      expect(ChordPro.parse('{title: A}\n{ns}\n{ns}\n').songs, hasLength(1));
    });

    test('a file with only {new_song} still has one empty song', () {
      expect(ChordPro.parse('{ns}').songs, hasLength(1));
    });

    group('a {new_song} with a selector', () {
      const source = '{title: A}\n{ns-ukulele toc=no}\nb\n';

      test('starts a song when the selector applies', () {
        final songs = ChordPro.parse(source, selectors: {'ukulele'}).songs;
        expect(songs, hasLength(2));
        expect(songs.last.tocSuppressed, isTrue);
      });

      test('is ignored when the selector does not apply', () {
        final song = ChordPro.parse(source).songs.single;
        expect(song.tocSuppressed, isFalse);
        expect(song.sections.single.lines, hasLength(1));
        expect(song.directives.map((d) => d.name), ['title', 'ns']);
      });

      test('is ignored in a tab and adds no line to it', () {
        final song =
            ChordPro.parse('{sot}\nx\n{ns-ukulele}\ny\n{eot}').songs.single;
        expect(
          song.sections.single.lines.map((l) => l.verbatim),
          ['x', 'y'],
        );
      });
    });

    test('preserves directives in source order', () {
      const source = '{title: X}\n{capo: 2}\n{artist: Y}';
      final song = ChordPro.parseSong(source);
      expect(
        song.directives.map((d) => d.name).toList(),
        ['title', 'capo', 'artist'],
      );
    });

    test('parses the example file', () {
      final source =
          File('example/knockin_on_heavens_door.cho').readAsStringSync();
      final song = ChordPro.parseSong(source);
      expect(song.metadata.titles.single, "Knockin' on Heaven's Door");
      expect(song.metadata.artists, ['Bob Dylan']);
      expect(song.metadata.key, 'G');
      expect(song.metadata.tempo, 68);
    });

    test('parses the House of the Rising Sun example', () {
      final source =
          File('example/house_of_the_rising_sun.cho').readAsStringSync();
      final song = ChordPro.parseSong(source);
      expect(song.metadata.titles.single, 'The House of the Rising Sun');
      expect(song.metadata.subtitles, ['Traditional']);
      expect(song.metadata.artists, ['The Animals']);
      expect(song.metadata.key, 'Am');
      expect(song.metadata.time, '6/8');
      expect(song.metadata.tempo, 76);
      expect(song.metadata.capo, 0);

      final verses =
          song.sections.where((s) => s.kind == SectionKind.verse).toList();
      expect(verses, hasLength(2));
      expect(verses.map((s) => s.label), ['Verse 1', 'Verse 2']);
    });

    test('parses the Scarborough Fair example', () {
      final source = File('example/scarborough_fair.cho').readAsStringSync();
      final song = ChordPro.parseSong(source);
      expect(song.metadata.titles.single, 'Scarborough Fair');
      expect(song.metadata.composers, ['Anonymous']);
      expect(song.metadata.lyricists, ['Anonymous']);
      expect(song.metadata.key, 'Em');
      expect(song.metadata.time, '3/4');
      expect(song.metadata.capo, 4);

      expect(song.chordDefinitions.map((d) => d.name), ['Em', 'D']);

      final kinds = song.sections.map((s) => s.kind).toList();
      expect(kinds, contains(SectionKind.verse));
      expect(kinds, contains(SectionKind.chorus));
      expect(kinds, contains(SectionKind.tab));

      expect(
        song.customExtensions.map((d) => d.name),
        ['x_difficulty'],
      );
    });

    test(r'does not throw on a signed `\u` escape', () {
      final result = ChordPro.parse(r'Hello \u-041 world');
      expect(result.diagnostics, isEmpty);
      expect(result.songs.single.sections.single.lines, hasLength(1));
    });
  });
}

/// The recipe of doc/features/chords.md, to be kept in step with it.
String _fromGerman(String line) => line.replaceAllMapped(
      RegExp(r'(\[|\{(?:meta[:\s]\s*)?key[:\s]\s*\[?)([^\]}]+)'),
      (match) => match[1] == '[' && Chord.tryParse(match[2]!) == null
          ? match[0]!
          : match[1]! +
              match[2]!.replaceAllMapped(
                RegExp('(^|/)(?:H|B(?!es|[b♭#♯]))'),
                (note) => '${note[1]}${note[0]!.endsWith('H') ? 'B' : 'Bb'}',
              ),
    );
