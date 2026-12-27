import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

void main() {
  group('Metadata', () {
    test('collects titles, artists, and typed scalars', () {
      const source = '''
{title: Song A}
{t: Song A Alt}
{artist: Alice}
{artist: Bob}
{year: 2024}
{capo: 3}
{key: D}
''';
      final song = ChordPro.parseSong(source);
      expect(song.metadata.titles, ['Song A', 'Song A Alt']);
      expect(song.metadata.artists, ['Alice', 'Bob']);
      expect(song.metadata.year, 2024);
      expect(song.metadata.capo, 3);
      expect(song.metadata.key, 'D');
    });

    test('desugars {meta: key value} into typed fields', () {
      const source = '{meta: artist Carol}\n{meta: year 1999}';
      final song = ChordPro.parseSong(source);
      expect(song.metadata.artists, ['Carol']);
      expect(song.metadata.year, 1999);
    });

    test('routes unknown metadata names into other', () {
      final song = ChordPro.parseSong('{mood: calm}\n{mood: bright}');
      expect(song.metadata.other['mood'], ['calm', 'bright']);
    });

    test('ignores non-integer values for int fields', () {
      final song = ChordPro.parseSong('{year: not-a-year}');
      expect(song.metadata.year, isNull);
    });

    test('isEmpty on a directive-less document', () {
      final song = ChordPro.parseSong('plain lyrics with no directives');
      expect(song.metadata.isEmpty, isTrue);
    });

    test('captures sortartist scalar', () {
      final song = ChordPro.parseSong('{sortartist: Dylan, Bob}');
      expect(song.metadata.sortArtist, 'Dylan, Bob');
      expect(song.metadata.isEmpty, isFalse);
    });

    test('collects tag list in source order', () {
      const source = '{tag: holiday}\n{tag: acoustic}';
      final song = ChordPro.parseSong(source);
      expect(song.metadata.tags, ['holiday', 'acoustic']);
    });

    test('collects arranger list in source order', () {
      const source = '{arranger: Alice}\n{arranger: Bob}';
      final song = ChordPro.parseSong(source);
      expect(song.metadata.arrangers, ['Alice', 'Bob']);
    });

    test('{meta: arranger …} desugars into arrangers list', () {
      final song = ChordPro.parseSong('{meta: arranger Eve}');
      expect(song.metadata.arrangers, ['Eve']);
    });

    test('arranger populates isEmpty to false', () {
      final song = ChordPro.parseSong('{arranger: Dave}');
      expect(song.metadata.isEmpty, isFalse);
    });

    test('reserves auto-generated meta names from .other', () {
      const reserved = [
        '_key',
        'key.print',
        'key.sound',
        'key_actual',
        'key_from',
        'today',
        'songindex',
        'songsource',
        'chords',
        'numchords',
        'page',
        'pages',
        'pageno',
        'pagerange',
        'page.class',
        'page.side',
        'chordpro',
        'chordpro.version',
        'chordpro.songsource',
        'instrument',
        'instrument.type',
        'instrument.description',
        'tuning',
        'user',
        'user.name',
        'user.fullname',
      ];
      for (final name in reserved) {
        final song = ChordPro.parseSong('{meta: $name colliding}');
        expect(
          song.metadata.other.containsKey(name),
          isFalse,
          reason: '$name must not be writable from {meta:}',
        );
      }
    });

    test('keeps non-metadata directives out of metadata.other', () {
      const sources = [
        '{start_of_verse: Verse 1}\n{end_of_verse}',
        '{start_of_solo: Solo}\n{end_of_solo}',
        '{chorus: Final}',
        '{comment: softly}',
        '{image: src="cover.png"}',
        '{define: G base-fret 1 frets 3 2 0 0 0 3}',
        '{chord: G}',
        '{textfont: serif}',
        '{ts: 12}',
        '{titles: left}',
        '{diagrams: off}',
        '{grid: on}',
        '{pagetype: a4}',
        '{new_song: toc=no}',
      ];
      for (final source in sources) {
        final song = ChordPro.parseSong(source);
        expect(song.metadata.other, isEmpty, reason: source);
        expect(song.metadata.isEmpty, isTrue, reason: source);
        expect(song.directives, isNotEmpty, reason: source);
      }
    });

    test('{meta} items named like a directive still land in other', () {
      final song = ChordPro.parseSong('{meta: textfont Times}');
      expect(song.metadata.other, {
        'textfont': ['Times'],
      });
    });

    test('keeps x_ custom extensions out of metadata.other', () {
      const source = '{x_myapp_id: 42}\n{mood: bright}';
      final song = ChordPro.parseSong(source);
      expect(song.metadata.other, {
        'mood': ['bright'],
      });
      expect(
        song.customExtensions.map((d) => d.name).toList(),
        ['x_myapp_id'],
      );
    });

    group('a value with `; `', () {
      test('is split into several values', () {
        final m = ChordPro.parseSong('''
{artist: A; B}
{sortartist: C; D}
{copyright: 1970 E; 1980 F}
{album: G; H}
{time: 3/4; 4/4}
{tempo: 90; 100}
{tag: x; y}
{meta: mood happy; sad}
''').metadata;
        expect(m.artists, ['A', 'B']);
        expect(m.sortArtists, ['C', 'D']);
        expect(m.copyrights, ['1970 E', '1980 F']);
        expect(m.albums, ['G', 'H']);
        expect(m.times, ['3/4', '4/4']);
        expect(m.tempos, [90, 100]);
        expect(m.tags, ['x', 'y']);
        expect(m.other['mood'], ['happy', 'sad']);
      });

      test('is one value without the space', () {
        final m = ChordPro.parseSong('{artist: A;B}').metadata;
        expect(m.artists, ['A;B']);
      });

      test('has no empty values', () {
        final m = ChordPro.parseSong('{composer: ; Z}').metadata;
        expect(m.composers, ['Z']);
      });

      test('stays whole in {title} and {subtitle}, but not in {meta}', () {
        final m = ChordPro.parseSong(
          '{title: A; B}\n{subtitle: C; D}\n'
          '{meta: title E; F}\n{meta: subtitle G; H}',
        ).metadata;
        expect(m.titles, ['A; B', 'E', 'F']);
        expect(m.subtitles, ['C; D', 'G', 'H']);
      });

      test('stays whole with metadataAutosplit: false', () {
        const source = '{artist: A; B}\n{album: C; D}';
        final m = ChordPro.parseSong(source, metadataAutosplit: false).metadata;
        expect(m.artists, ['A; B']);
        expect(m.albums, ['C; D']);
        final result = ChordPro.parse(source, metadataAutosplit: false);
        expect(result.songs.single.metadata, m);
      });
    });

    test('every {album} and {copyright} is kept', () {
      final m = ChordPro.parseSong('''
{album: A}
{album: B; C}
{copyright: 1970 D}
{copyright: 1980 E; 1990 F}
''').metadata;
      expect(m.albums, ['A', 'B', 'C']);
      expect(m.album, 'B; C');
      expect(m.copyrights, ['1970 D', '1980 E', '1990 F']);
      expect(m.copyright, '1980 E; 1990 F');
    });

    test('an item without a value adds nothing', () {
      final result = ChordPro.parse(
        '{artist:}\n{key:}\n{year:}\n{meta: mood}\n{meta: mood:}\n{album: }',
      );
      expect(result.songs.single.metadata.isEmpty, isTrue);
      expect(result.diagnostics, isEmpty);
    });

    test('{meta} takes a colon after the name of the item', () {
      final m = ChordPro.parseSong(
        '{meta: artist: A}\n{meta: artist : B}\n{meta: artist:C}\n'
        '{meta: link: https://example.org/a b}',
      ).metadata;
      expect(m.artists, ['A', 'B', 'C']);
      expect(m.other, {
        'link': ['https://example.org/a b'],
      });
    });

    test('{key} takes a chord in brackets', () {
      expect(ChordPro.parseSong('{key: [F#m]}').metadata.key, 'F#m');
    });

    test('{key} takes the first of its values that names a key', () {
      final result = ChordPro.parse('{key: C; D}\n{key: Foo; Am}\n{key: Bar}');
      expect(result.songs.single.metadata.keys, ['C', 'Am', 'Bar']);
      expect(
        result.diagnostics.map((d) => (d.code, d.span.line)),
        [(DiagnosticCode.invalidKey, 2), (DiagnosticCode.invalidKey, 3)],
      );
    });

    test('durationValue reads seconds and a time', () {
      Duration? parse(String value) =>
          ChordPro.parseSong('{duration: $value}').metadata.durationValue;

      const song = Duration(minutes: 4, seconds: 28);
      expect(parse('268'), song);
      expect(parse('4:28'), song);
      expect(parse('04:28'), song);
      expect(parse('00:04:28'), song);
      expect(parse('T00:04:28'), song);
      expect(
        parse('1:04:28'),
        const Duration(hours: 1, minutes: 4, seconds: 28),
      );
      expect(parse('90.5'), const Duration(seconds: 90, milliseconds: 500));
      expect(parse('about 4 minutes'), isNull);
      expect(parse('1:2:3:4'), isNull);
      expect(parse('99999999999999999999'), isNull);
      expect(parse('99999999999999999999:00'), isNull);
      expect(const Metadata().durationValue, isNull);
    });

    group('in a section hidden by its selector', () {
      const source = '''
{key: C}
{start_of_verse-ukulele}
{key: D}
{artist: A}
{meta: mood sad}
{chordfont: Times}
a
{end_of_verse}
{artist: B}
''';

      test('metadata and formatting do not count', () {
        final song = ChordPro.parseSong(source);
        expect(song.metadata.keys, ['C']);
        expect(song.metadata.artists, ['B']);
        expect(song.metadata.other, isEmpty);
        expect(song.formatting.isEmpty, isTrue);
        expect(
          song.directives.map((d) => d.name),
          containsAllInOrder(['key', 'key', 'artist', 'meta', 'chordfont']),
        );
      });

      test('they count when the selector is active', () {
        final song = ChordPro.parseSong(source, selectors: {'ukulele'});
        expect(song.metadata.keys, ['C', 'D']);
        expect(song.metadata.artists, ['A', 'B']);
        expect(song.formatting.forTarget('chord').font, 'Times');
      });

      test('strict does not count its {key}', () {
        final result = ChordPro.parse(
          '{sov-ukulele}\n{key: D}\na\n{eov}',
          strict: true,
        );
        expect(
          result.diagnostics.map((d) => d.code),
          [DiagnosticCode.missingKey],
        );
      });
    });
  });
}
