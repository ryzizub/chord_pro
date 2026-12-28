import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

void main() {
  group('Song.transposed', () {
    test('captures {transpose} directive as metadata', () {
      const source = '{transpose: 3}\n[C]hello';
      final song = ChordPro.parseSong(source);
      expect(song.metadata.transpose, 3);
    });

    test('shifts every chord token in every section', () {
      const source = '''
{title: Demo}
{key: C}
[C]hello [G]world
{start_of_chorus}
[Am]chorus [F]line
{end_of_chorus}
''';
      final transposed = ChordPro.parseSong(source).transposed(2);
      final loose = transposed.sections.first;
      final chordRoots = loose.lines.first.tokens
          .whereType<ChordToken>()
          .map((c) => c.chord?.root)
          .toList();
      expect(chordRoots, ['D', 'A']);

      final chorus = transposed.sections.last;
      final chorusRoots = chorus.lines.first.tokens
          .whereType<ChordToken>()
          .map((c) => c.chord?.root)
          .toList();
      expect(chorusRoots, ['B', 'G']);
    });

    test('updates the song key', () {
      final song = ChordPro.parseSong('{key: G}\n[G]hi');
      expect(song.transposed(2).metadata.key, 'A');
    });

    test('zero-step transposition leaves the song equal', () {
      final song = ChordPro.parseSong('''
{title: Demo}
{key: Ebm}
{capo: 2}
{transpose: -3f}
[Ebm]hi [Cb/Es]you [Bbb]and [H7]me [Chorus]
{key: am}
{comment: Slowly [C] [(Es)]}
{define: [Es]}
{image: chord="[Es]"}
[f/gis]la [Es (Cb)]la [<b>Es</b>]la [Fis♭9]la [4m]la
''');
      expect(song.transposed(0), equals(song));
    });

    test('leaves the {transpose} of the song in effect', () {
      final song = ChordPro.parseSong('{transpose: 3}\n[C]hi').transposed(2);
      expect(song.metadata.transpose, equals(3));
      expect(_pitches(song).single.transposition, equals(3));
    });

    test('zero-step transposition respells to the requested accidentals', () {
      final song = ChordPro.parseSong('{key: C#}\n[C#]hi [D#m]there');
      final flat = song.transposed(0, accidentals: AccidentalPreference.flats);
      expect(_chords(flat), ['Db', 'Ebm']);
      expect(flat.metadata.key, 'Db');
    });

    test('an octave transposition keeps the pitch class', () {
      final song = ChordPro.parseSong('[G]hi');
      expect(_chords(song.transposed(12)), ['G']);
      expect(_chords(song.transposed(-12)), ['G']);
    });

    test('names the chords by the new key', () {
      const songs = {
        '{key: Es}\n[Es] [Bes7] [As] [C/Es] [Esm7]': 'F C7 Bb D/F Fm7',
        '{key: Gb}\n[Cb] [Fb] [E#dim] [B#] [Gb]': 'Db Gb Gdim D Ab',
        '{key: G}\n[G] [Bb] [D/F#] [Eb] [G#dim]': 'A C E/G# F A#dim',
        '{key: Em}\n[Em] [B7/D#] [F#dim]': 'F#m C#7/E# G#dim',
      };
      expect(
        {for (final source in songs.keys) source: _movedChords(source, 2)},
        equals(songs),
      );
    });

    test('names the chords of a line by the key in effect there', () {
      const source = '[Eb] [G#]\n'
          '{key: C}\n[Eb] [G#]\n'
          '{key: E}\n[D#m] [G#m] [C#m]';
      // The lines before the first {key} belong to it too.
      expect(
        _movedChords(source, 5),
        equals('Ab C# Ab C# G#m C#m F#m'),
      );
      final keys = ChordPro.parseSong(source).transposed(5).metadata.keys;
      expect(keys, equals(['F', 'A']));
    });

    test('writes a song without a key in sharps up and in flats down', () {
      // directives-transpose: "a positive value will use sharps, while a
      // negative value will use flats".
      expect(_movedChords('[C] [F] [Gm/Bb]', 1), equals('C# F# G#m/B'));
      expect(_movedChords('[C] [F] [Gm/Bb]', -2), equals('Bb Eb Fm/Ab'));
    });

    test('goes there and back again', () {
      const source = '{key: Bb}\n'
          '[Bb] [Eb/G] [D7/F#] [Gm] [Adim] [Ab] [Db] [Edim] [/F] [Gm/F#]';
      final song = ChordPro.parseSong(source);
      for (var shift = -11; shift <= 11; shift++) {
        expect(
          song.transposed(shift).transposed(-shift),
          equals(song),
          reason: '$shift',
        );
      }
    });

    test('forceCommonKeys gives a song in an uncommon key its common name', () {
      const source = '{key: D#}\n[D#] [G#/B#] [A#7] [B#m]';
      final song = ChordPro.parseSong(source);
      final common = song.transposed(0, forceCommonKeys: true);
      expect(common.metadata.key, equals('Eb'));
      expect(_chords(common), equals(['Eb', 'Ab/C', 'Bb7', 'Cm']));
    });

    test('forceCommonKeys leaves the chords of a common key alone', () {
      final song = ChordPro.parseSong('{key: E}\n[E] [C#m] [G#m] [E/G#]');
      expect(song.transposed(0, forceCommonKeys: true), equals(song));
    });

    test('forceCommonKeys wins over a preference that asks for a bad key', () {
      final song = ChordPro.parseSong('{key: C}\n[C] [F] [G/B]').transposed(
        3,
        accidentals: AccidentalPreference.sharps,
        forceCommonKeys: true,
      );
      expect(song.metadata.key, equals('Eb'));
      expect(_chords(song), equals(['Eb', 'Ab', 'Bb/D']));
    });

    test('moves a chord definition in brackets once', () {
      // directives-define: "The chord definition is not transposed or
      // transcoded unless you write the chord name between chord brackets".
      final song = ChordPro.parseSong(
        '{key: C}\n{define: [Eb]}\n{define: [C/E]}\n'
        '{define: C frets x 3 2 0 1 0}\n{define: [Foo]}',
      ).transposed(7);
      expect(
        song.chordDefinitions.map((definition) => definition.name),
        equals(['Bb', 'G/B', 'C', 'Foo']),
      );
      expect(
        song.chordDefinitions.map((definition) => definition.raw),
        equals(['[Bb]', '[G/B]', 'C frets x 3 2 0 1 0', '[Foo]']),
      );
      expect(song.chordDefinitions.first.isTransposable, isTrue);
    });

    test('moves the chord of a {chord} in brackets', () {
      // The rule of {define} above, which directives-chord refers to.
      final song = ChordPro.parseSong(
        '{key: C}\n{chord: [Eb]}\n{chord: Am}\n{sov}\n[C]la\n{chord: [C/E]}',
      ).transposed(7);
      final shown = song.sections
          .expand((section) => section.lines)
          .expand((line) => line.chordDiagrams);
      expect(shown.map((chord) => chord.name), equals(['Bb', 'Am', 'G/B']));
      expect(shown.map((chord) => chord.raw), equals(['[Bb]', 'Am', '[G/B]']));
      expect(song.chordDefinitions, isEmpty);
    });

    test('moves the chord of an image in brackets', () {
      final song = ChordPro.parseSong(
        '{image: chord="[Am7]" scale=2}\n{image: chord="Am7"}',
      ).transposed(2);
      final images = song.sections.single.lines.map((line) => line.image!);
      expect(images.map((image) => image.chord), equals(['[Bm7]', 'Am7']));
      expect(
        images.first.attributes,
        equals({'chord': '[Bm7]', 'scale': '2'}),
      );
      expect(images.first.scale, equals('2'));
    });

    test('leaves a bracketed word as written', () {
      final song = ChordPro.parseSong('[Chorus]la [G]la [D.C.]la [Bis]');
      expect(_chords(song.transposed(2)), ['Chorus', 'A', 'D.C.', 'Bis']);
    });

    test('moves the key of a song in a mode', () {
      const keys = {
        'D dorian': 'E dorian',
        'Gmix': 'Amix',
        'A minor': 'B minor',
        'Es': 'F',
        'C#': 'Eb',
        'Fm': 'Gm',
        'Em': 'F#m',
        'C#m': 'D#m',
        'am': 'bm',
        'es': 'f',
        'C/Am': 'D/Bm',
        'free': 'free',
        'Chorus': 'Chorus',
      };
      for (final MapEntry(:key, value: moved) in keys.entries) {
        final song = ChordPro.parseSong('{key: $key}').transposed(2);
        expect(song.metadata.key, equals(moved));
      }
    });

    test('keeps section attributes', () {
      final song = ChordPro.parseSong(
        '{start_of_grid: 4x4}\n| [C] |\n{end_of_grid}',
      );
      final moved = song.transposed(2);
      expect(moved.sections.first.attributes, {'shape': '4x4'});
      expect(moved.sections.first.gridAttributes?.measures, 4);
      expect(moved.sections.first.gridAttributes?.beats, 4);
    });

    test('keeps the shape and the cells of a grid', () {
      final song = ChordPro.parseSong(
        '{sog: 2x3}\n| . |\n{eog}\n{sog}\nA | . / |S\n{eog}',
      );
      final moved = song.transposed(2);
      expect(
        moved.sections.map((s) => s.gridShape),
        [for (var i = 0; i < 2; i++) const GridShape(measures: 2, beats: 3)],
      );
      expect(
        moved.sections.map((s) => s.lines.single.grid),
        song.sections.map((s) => s.lines.single.grid),
      );
      expect(moved.sections.last.lines.single.grid?.tokens, hasLength(4));
    });
  });
}

String _movedChords(String source, int semitones) =>
    _chords(ChordPro.parseSong(source).transposed(semitones)).join(' ');

/// The pitch at every line of [song].
List<SongPitch> _pitches(Song song) => [
      for (final section in song.sections)
        for (final line in section.lines) song.pitchAt(line.span),
    ];

List<String> _chords(Song song) => [
      for (final section in song.sections)
        for (final line in section.lines)
          for (final token in line.tokens)
            if (token is ChordToken) token.raw,
    ];
