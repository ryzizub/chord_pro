import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

/// The chords of each line of [section], in source order.
List<String> _lines(Section section) => [
      for (final line in section.lines)
        line.tokens.whereType<ChordToken>().map((token) => token.raw).join(' '),
    ];

/// The chords of each line of [song], without the choruses it recalls.
List<String> _chords(Song song) => song.sections.expand(_lines).toList();

/// The chords of each chorus that [song] recalls.
List<List<String>> _recalled(Song song) => [
      for (final section in song.sections)
        if (section.isChorusRecall) _lines(song.recalledChorus(section)!),
    ];

/// The keys at each line of [song].
List<String?> _keys(Song song) => [
      for (final section in song.sections)
        for (final line in section.lines) song.pitchAt(line.span).key,
    ];

const _modulating = '''
{key: C}
[C]one [Eb]two
{transpose: 2}
[C]one [Eb]two
{transpose: 3}
[C]one [Eb]two
{transpose}
[C]one [Eb]two
{transpose}
[C]one [Eb]two
''';

void main() {
  group('Song.resolved', () {
    test('applies the sum of every {transpose} before a line', () {
      final played = ChordPro.parseSong(_modulating).resolved();
      expect(_chords(played), equals(['C Eb', 'D F', 'F Ab', 'D F', 'C Eb']));
      expect(_keys(played), equals(['C', 'D', 'F', 'D', 'C']));
    });

    test('adds the semitones of the caller', () {
      final played = ChordPro.parseSong(_modulating).resolved(semitones: 7);
      expect(_chords(played), equals(['G Bb', 'A C', 'C Eb', 'A C', 'G Bb']));
      expect(_keys(played), equals(['G', 'A', 'C', 'A', 'G']));
    });

    test('leaves a song without a {transpose} equal', () {
      final song = ChordPro.parseSong('''
{key: Ebm}
{capo: 2}
{soc: Refrain}
[Ebm]one [Cb]two [Chorus]
{eoc}
{key: x}
{chorus}
{comment: Slowly [Bbb]}
{define: [Es]}
{key: Gb}
{chorus: Last}
''');
      expect(song.resolved(), equals(song));
    });

    test('gives an equal song when it is resolved again', () {
      final song = ChordPro.parseSong('''
[C#]zero
{key: C}
{capo: 2}
{transpose: 3s}
{soc}
[C]one [Eb]two
{transpose: 1}
[C]one [Eb]two
{eoc}
{transpose: -5f}
{chorus}
{capo: 4}
{key: Am}
[Am]three
{chorus}
''');
      for (final played in [
        song.resolved(),
        song.resolved(decapo: true),
        song.resolved(semitones: 5, accidentals: AccidentalPreference.flats),
        song.resolved(semitones: 1, forceCommonKeys: true, decapo: true),
      ]) {
        expect(played.resolved(), equals(played));
        expect(_recalled(played.resolved()), equals(_recalled(played)));
      }
    });

    test('has nothing left to apply', () {
      final song = ChordPro.parseSong(
        '{key: C}\n{capo: 2}\n{transpose: 3f}\n[C]la',
      );
      final line = song.sections.single.lines.single.span;

      final played = song.resolved();
      expect(played.metadata.transpose, isNull);
      expect(played.metadata.transposeQualifier, TransposeQualifier.none);
      expect(played.metadata.capo, equals(2));
      expect(
        played.pitchAt(line),
        equals(
          SongPitch(span: song.pitchAt(line).span, key: 'Eb', capo: 2),
        ),
      );

      final withoutCapo = song.resolved(decapo: true);
      expect(withoutCapo.metadata.capo, isNull);
      expect(
        withoutCapo.pitchAt(line),
        equals(SongPitch(span: song.pitchAt(line).span, key: 'F')),
      );
    });

    test('moves by the capo in effect at a line with decapo', () {
      final song = ChordPro.parseSong('''
{key: G}
[G]one
{capo: 2}
[G]two
{transpose: 1}
[G]three
{capo: 0}
[G]four
''');
      final played = song.resolved(decapo: true);
      expect(_chords(played), equals(['G', 'A', 'Bb', 'Ab']));
      expect(_keys(played), equals(['G', 'A', 'Bb', 'Ab']));
    });

    test('keeps the source in the directives', () {
      final song = ChordPro.parseSong(_modulating);
      expect(song.resolved().directives, equals(song.directives));
    });

    test('moves comments, images and definitions where they stand', () {
      final song = ChordPro.parseSong('''
{key: C}
{define: [C]}
{transpose: 2}
{define: [C]}
{comment: Intro [C]}
{image: chord="[C]"}
{define: C}
{chord: [C]}
''');
      final played = song.resolved();
      expect(
        played.chordDefinitions.map((definition) => definition.name),
        equals(['C', 'D', 'C']),
      );
      final lines = played.sections.single.lines;
      expect(lines.first.comment, equals('Intro [D]'));
      expect(lines[1].image?.chord, equals('[D]'));
      expect(lines.last.chordDiagrams.single.name, equals('D'));
    });

    group('names the chords', () {
      test('sharp or flat after the letter of the {transpose}', () {
        final played = ChordPro.parseSong('''
{key: C}
{transpose: 3s}
[C]one [G/B]two
{transpose: 0}
[C]one [G/B]two
{transpose: 0f}
[C]one [G/B]two
{transpose: 0k}
[A]one [E/G#]two
''').resolved();
        expect(
          _chords(played),
          equals(['D# A#/D', 'D# A#/D', 'Eb Bb/D', 'C G/B']),
        );
        expect(_keys(played), equals(['Eb', 'Eb', 'Eb', 'Eb']));
      });

      test('after the letter also when the chords do not move', () {
        final played = ChordPro.parseSong(
          '{key: C}\n{transpose: 0f}\n[A#]la [D#m/F#]la',
        ).resolved();
        expect(_chords(played), equals(['Bb Ebm/Gb']));
      });

      test('after the caller, whatever the letter says', () {
        final played = ChordPro.parseSong(
          '{key: C}\n{transpose: 3s}\n[C]la',
        ).resolved(accidentals: AccidentalPreference.flats);
        expect(_chords(played), equals(['Eb']));
      });

      test('after the sign of the sum without a key', () {
        final played = ChordPro.parseSong('''
[Eb]zero
{transpose: 2}
[E]up
{transpose: -3}
[E]down
{transpose: 4}
[F]up
{transpose: -3}
[Eb]zero
''').resolved();
        expect(_chords(played), equals(['Eb', 'F#', 'Eb', 'G#', 'Eb']));
      });

      test('after the sum of the song, the capo and the caller', () {
        final song = ChordPro.parseSong('{capo: 3}\n{transpose: -2}\n[C]la');
        expect(_chords(song.resolved()), equals(['Bb']));
        expect(_chords(song.resolved(decapo: true)), equals(['C#']));
        expect(_chords(song.resolved(semitones: 5)), equals(['D#']));
      });

      test('by the common key with forceCommonKeys', () {
        final song = ChordPro.parseSong('{key: D#}\n{transpose: 12}\n[G#]la');
        expect(_chords(song.resolved()), equals(['G#']));
        expect(_chords(song.resolved(forceCommonKeys: true)), equals(['Ab']));
      });

      test('by the common key also when a letter asks for the other one', () {
        final song = ChordPro.parseSong(
          '{key: C}\n{transpose: 3s}\n[C]la [G/B]la',
        );
        expect(_chords(song.resolved()), equals(['D# A#/D']));
        expect(
          _chords(song.resolved(forceCommonKeys: true)),
          equals(['Eb Bb/D']),
        );
      });

      test('from the chord for a bass in a song without a key', () {
        final song = ChordPro.parseSong(
          '[C/E]la\n{transpose: -1}\n[C/E]la\n{transpose: 2}\n[C/E]la',
        );
        expect(_chords(song.resolved()), equals(['C/E', 'B/D#', 'C#/E#']));
      });
    });

    group('gives the metadata', () {
      List<String> keys(String source) =>
          ChordPro.parseSong(source).resolved().metadata.keys;

      test('the key of the first chord after each {key}', () {
        expect(keys('{key: C}\n{transpose: 2}\n[C]la'), equals(['D']));
        expect(keys('{transpose: 2}\n{key: C}\n[C]la'), equals(['D']));
        expect(keys('{key: C}\n[C]la\n{transpose: 2}\n[C]la'), equals(['C']));
        expect(
          keys('{key: C}\nIntro\n{c: Slowly}\n{transpose: 2}\n[C]la'),
          equals(['D']),
        );
        expect(
          keys('{key: C}\n{transpose: 2}\n[C]la\n{key: F}\n{transpose: 3}'),
          equals(['D', 'Bb']),
        );
        expect(
          keys('{soc}\n[C]la\n{eoc}\n{key: C}\n{chorus}\n{transpose: 2}\n[C]a'),
          equals(['C']),
        );
        expect(
          keys('{key: C}\n{chorus}\n{transpose: 2}\n[C]la'),
          equals(['D']),
        );
      });

      test('a key written as {meta: key}', () {
        expect(
          keys('{meta: key C}\n{transpose: 2}\n[C]la'),
          equals(['D']),
        );
        expect(
          keys('{meta: key: C}\n{transpose: 2}\n[C]la\n{transpose}\n[C]la'),
          equals(['D']),
        );
      });

      test('no key of a section that its selector hides', () {
        // directives: the selection "applies to _everything_ in the section".
        const source = '{key: C}\n{sov-ukulele}\n{key: D}\n[C]la\n{eov}\n[C]la';
        expect(keys(source), equals(['C']));
        final song = ChordPro.parseSong(source);
        expect(song.metadata.keys, equals(['C']));
        expect(song.resolved(), equals(song));
      });

      test('the key of a song without chords', () {
        expect(keys('{key: C}\n{transpose: 2}'), equals(['D']));
        expect(keys('{key: C}\n{key: G}\n{transpose: 2}'), equals(['C', 'A']));
      });
    });

    test('ignores a {transpose} with an inactive selector', () {
      const source = '{key: C}\n{transpose-piano: 2}\n[C]la';
      expect(_chords(ChordPro.parseSong(source).resolved()), equals(['C']));
      expect(
        _chords(
          ChordPro.parseSong(source, selectors: {'piano'}).resolved(),
        ),
        equals(['D']),
      );
    });

    test('can be transposed afterwards', () {
      final song = ChordPro.parseSong(_modulating);
      expect(
        _chords(song.resolved().transposed(7)),
        equals(_chords(song.resolved(semitones: 7))),
      );
    });
  });

  group('Song.recalledChorus', () {
    test('gives the last chorus before the recall', () {
      final song = ChordPro.parseSong('''
{chorus}
{soc: First}
[C]one
{eoc}
{chorus}
{soc: Second}
[G]two
{eoc}
{chorus: Last}
{soc}
[D]three
{eoc}
''');
      final recalls =
          song.sections.where((section) => section.isChorusRecall).toList();
      final choruses = recalls.map(song.recalledChorus).toList();
      expect(choruses.first, isNull);
      expect(choruses.map((chorus) => chorus?.label), [null, 'First', 'Last']);
      expect(
        choruses.skip(1).map((chorus) => _lines(chorus!)),
        equals([
          ['C'],
          ['G'],
        ]),
      );
      expect(choruses.last!.kind, equals(SectionKind.chorus));
      expect(choruses.last!.isChorusRecall, isFalse);
      expect(choruses.last!.span, equals(recalls.last.span));
    });

    test('gives null for a section that recalls nothing', () {
      final song = ChordPro.parseSong('{soc}\n[C]one\n{eoc}\n{chorus}');
      expect(song.recalledChorus(song.sections.first), isNull);
    });

    test('leaves out a chorus with an inactive selector', () {
      final song = ChordPro.parseSong('''
{soc}
[C]one
{eoc}
{soc-piano}
[G]two
{eoc-piano}
{chorus}
''');
      expect(
        _recalled(song),
        equals([
          ['C'],
        ]),
      );
    });

    test('has the pitch of the recall in a resolved song', () {
      final song = ChordPro.parseSong('''
{key: C}
{soc}
[C]one [Eb]two
{eoc}
{transpose: 2}
{chorus}
{transpose: 3}
{chorus}
''');
      expect(
        _recalled(song),
        equals([
          ['C Eb'],
          ['C Eb'],
        ]),
      );
      expect(
        _recalled(song.resolved()),
        equals([
          ['D F'],
          ['F Ab'],
        ]),
      );
      expect(
        _recalled(song.resolved(semitones: 7)),
        equals([
          ['A C'],
          ['C Eb'],
        ]),
      );
    });

    test('keeps a {transpose} inside the chorus', () {
      final song = ChordPro.parseSong('''
{key: C}
{soc}
[C]one
{transpose: 2}
[C]two
{eoc}
{chorus}
{transpose: 3}
{chorus}
''');
      expect(
        _recalled(song.resolved()),
        equals([
          ['C', 'D'],
          ['Eb', 'F'],
        ]),
      );
    });

    test('counts a {transpose} up to the end of the chorus as its own', () {
      final song = ChordPro.parseSong('''
{key: C}
{soc}
[C]one
{transpose: 2}
{eoc}
{chorus}
{transpose: 1}
{chorus}
''');
      expect(
        _recalled(song.resolved()),
        equals([
          ['C'],
          ['Db'],
        ]),
      );
    });

    test('ends a chorus without an end at its last line', () {
      final song = ChordPro.parseSong('''
{key: C}
{soc}
[C]one
{transpose: 2}
{sov}
[C]two
{eov}
{chorus}
{soc}
[G]three
{eoc}
''');
      expect(
        _recalled(song.resolved()),
        equals([
          ['D'],
        ]),
      );
    });

    test('is named by the pitch at the recall', () {
      final song = ChordPro.parseSong('''
{transpose: 5}
{soc}
[C#]one [Eb]two
{eoc}
{transpose: -3}
{chorus}
{transpose: -5}
{chorus}
{transpose: 3}
{chorus}
{transpose: 3f}
{chorus}
''');
      expect(
        _recalled(song.resolved()),
        equals([
          ['D# F'],
          ['Bb C'],
          ['C# Eb'],
          ['E Gb'],
        ]),
      );
    });

    test('moves by the capo at the recall with decapo', () {
      final song = ChordPro.parseSong(
        '{key: C}\n{soc}\n[C]one\n{eoc}\n{capo: 2}\n{chorus}',
      );
      expect(
        _recalled(song.resolved()),
        equals([
          ['C'],
        ]),
      );
      expect(
        _recalled(song.resolved(decapo: true)),
        equals([
          ['D'],
        ]),
      );
    });

    test('is named by the key with the capo and the letter', () {
      final song = ChordPro.parseSong('''
{key: Am}
{soc}
[Am]one [E/G#]two [F]three
{eoc}
{capo: 3}
{chorus}
{transpose: 1s}
{chorus}
''');
      expect(
        _recalled(song.resolved(decapo: true)),
        equals([
          ['Cm G/B Ab'],
          ['C#m G#/C A'],
        ]),
      );
    });

    test('moves on with a resolved song', () {
      final song = ChordPro.parseSong('''
{key: C}
{soc}
[C]one [Eb]two
{eoc}
{transpose: 2}
{chorus}
''');
      final both = song.resolved().transposed(5);
      expect(
        _recalled(both),
        equals([
          ['G Bb'],
        ]),
      );
      expect(
        _recalled(song.resolved().resolved(semitones: 5)),
        equals(_recalled(both)),
      );
      expect(both, equals(song.resolved(semitones: 5)));
    });
  });
}
