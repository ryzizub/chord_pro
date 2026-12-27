import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

/// The pitch at each line of lyrics in [song], in source order.
List<SongPitch> _pitches(Song song) => [
      for (final section in song.sections)
        for (final line in section.lines) song.pitchAt(line.span),
    ];

/// What [read] gives for the pitch at each line of [song].
List<T> _each<T>(Song song, T Function(SongPitch pitch) read) =>
    _pitches(song).map(read).toList();

/// The name of [key] after `{transpose: semitones}`.
String? _printedKey(String key, String semitones) {
  final song = ChordPro.parseSong(
    '{key: $key}\n{transpose: $semitones}\n[C]la',
  );
  return _pitches(song).single.printedKey;
}

/// The names of [key] after `{transpose}` with each of [semitones].
Map<int, String?> _printedKeys(String key, Iterable<int> semitones) =>
    {for (final n in semitones) n: _printedKey(key, '$n')};

/// The names of each of [keys] two semitones higher.
Map<String, String?> _upTwo(Iterable<String> keys) =>
    {for (final key in keys) key: _printedKey(key, '2')};

void main() {
  group('Song.pitchAt', () {
    test('adds up every {transpose} before the line', () {
      final song = ChordPro.parseSong('''
{key: C}
[C]one
{transpose: 2}
[C]two
{transpose: 3}
[C]three
{transpose}
[C]four
{transpose}
[C]five
{transpose}
[C]six
''');
      expect(
        _each(song, (pitch) => pitch.transposition),
        equals([0, 2, 5, 2, 0, 0]),
      );
      expect(
        _each(song, (pitch) => pitch.printedKey),
        equals(['C', 'D', 'F', 'D', 'C', 'C']),
      );
    });

    test('takes back a {transpose: 0} like any other', () {
      final song = ChordPro.parseSong('''
{key: Bm}
{transpose: 2f}
{transpose: -3}
{transpose: 0}
{transpose}
[Bm]la
''');
      final pitch = song.pitchAt(song.sections.single.lines.single.span);
      expect(pitch.transposition, equals(-1));
      expect(pitch.printedKey, equals('Bbm'));
    });

    test('tells the printed and the sounding key with a capo', () {
      // The example of Keys_And_Transpositions.
      final song = ChordPro.parseSong(
        '{capo: 2}\n{transpose: 1}\n{key: C}\n[C]la',
      );
      final pitch = _pitches(song).single;
      expect(
        pitch,
        equals(
          const SongPitch(
            span: SourceSpan(line: 3, column: 1, length: 8),
            key: 'C',
            capo: 2,
            transposition: 1,
          ),
        ),
      );
      expect(pitch.printedKey, equals('Db'));
      expect(pitch.soundingKey, equals('Eb'));
    });

    test('follows a {key} and a {capo} that change in the song', () {
      final song = ChordPro.parseSong('''
[C]before
{key: C}
{capo: 3}
[C]one
{key: D}
[D]two
{capo: 0}
[D]three
''');
      expect(
        _each(song, (pitch) => (pitch.key, pitch.capo, pitch.soundingKey)),
        equals([(null, 0, null), ('C', 3, 'Eb'), ('D', 3, 'F'), ('D', 0, 'D')]),
      );
    });

    test('reads {meta: key} and {meta: capo} but no {meta: transpose}', () {
      final song = ChordPro.parseSong(
        '{meta: key G}\n{meta: capo 2}\n{meta: transpose 3}\n[G]la',
      );
      final pitch = _pitches(song).single;
      expect((pitch.key, pitch.capo, pitch.transposition), equals(('G', 2, 0)));
    });

    test('reads values that hold several or stand in brackets', () {
      final song = ChordPro.parseSong(
        '{key: C; D}\n{capo: 1; 2}\n[C]la\n{key: [G]}\n[G]la',
      );
      expect(_each(song, (pitch) => pitch.key), equals(['C', 'G']));
      expect(_each(song, (pitch) => pitch.capo), equals([2, 2]));
    });

    test('keeps the letter of {transpose} until another letter comes', () {
      final song = ChordPro.parseSong('''
{transpose: 1f}
[C]one
{transpose: 2}
[C]two
{transpose: 1s}
[C]three
{transpose: 1k}
[C]four
{transpose}
[C]five
''');
      expect(
        _each(song, (pitch) => pitch.transposeQualifier),
        equals([
          TransposeQualifier.flats,
          TransposeQualifier.flats,
          TransposeQualifier.sharps,
          TransposeQualifier.followKey,
          TransposeQualifier.sharps,
        ]),
      );
    });

    test('ignores a value that it cannot read', () {
      final result = ChordPro.parse(
        '{transpose: 2}\n{transpose: high}\n{capo: x}\n{key}\n[C]la',
      );
      final pitch = _pitches(result.songs.single).single;
      expect(
        (pitch.key, pitch.capo, pitch.transposition),
        equals((null, 0, 2)),
      );
      expect(
        [for (final diagnostic in result.diagnostics) diagnostic.code],
        equals([
          DiagnosticCode.invalidNumericValue,
          DiagnosticCode.invalidNumericValue,
        ]),
      );
    });

    test('applies a directive only when its selector does', () {
      const source = '{key: C}\n{transpose-ukulele: 5}\n{capo-guitar: 2}\n'
          '{start_of_verse-ukulele}\n{transpose: 1}\n{end_of_verse}\n[C]la';
      SongPitch last(Set<String> selectors) =>
          _pitches(ChordPro.parseSong(source, selectors: selectors)).last;

      expect((last({}).transposition, last({}).capo), equals((0, 0)));
      expect(last({'guitar'}).capo, equals(2));
      expect(last({'ukulele'}).transposition, equals(6));
    });

    test('applies a selector that is a metadata item declared before', () {
      // directives: "exists and has a 'true' value".
      final song = ChordPro.parseSong(
        '{transpose-artist: 1}\n[C]la\n{artist: A}\n'
        '{transpose-artist: 2}\n[C]la',
      );
      expect(_each(song, (pitch) => pitch.transposition), equals([0, 2]));
    });

    test('starts anew with each song', () {
      final result = ChordPro.parse(
        '{key: C}\n{capo: 2}\n{transpose: 1}\n[C]la\n{new_song}\n[C]la\n'
        '{transpose}\n[C]la',
      );
      expect(
        _each(
          result.songs.last,
          (pitch) => (pitch.key, pitch.capo, pitch.transposition),
        ),
        equals([(null, 0, 0), (null, 0, 0)]),
      );
    });

    test('gives the pitch of a section, a comment and a chorus recall', () {
      final song = ChordPro.parseSong('''
{start_of_chorus}
[C]la
{end_of_chorus}
{transpose: 2}
{comment: louder}
{chorus}
''');
      expect(
        [
          for (final section in song.sections)
            song.pitchAt(section.span).transposition,
        ],
        equals([0, 2, 2]),
      );
    });

    test('moves the keys along with the song', () {
      final song = ChordPro.parseSong(
        '{key: C}\n{transpose: 1}\n[C]one\n{key: G}\n[G]two',
      ).transposed(2);
      expect(
        _each(
          song,
          (pitch) => (pitch.key, pitch.transposition, pitch.printedKey),
        ),
        equals([('D', 1, 'Eb'), ('A', 1, 'Bb')]),
      );
    });

    test('is without a key, capo and transposition in a song of no lines', () {
      const song = Song(metadata: Metadata());
      expect(
        song.pitchAt(const SourceSpan(line: 1, column: 1, length: 1)),
        equals(const SongPitch()),
      );
    });
  });

  group('Song.pitchChanges', () {
    test('lists the state after each directive that changes it', () {
      final song = ChordPro.parseSong('{key: C}\n[C]la\n{transpose: 2f}');
      expect(
        song.pitchChanges,
        equals(const [
          SongPitch(
            span: SourceSpan(line: 1, column: 1, length: 8),
            key: 'C',
          ),
          SongPitch(
            span: SourceSpan(line: 3, column: 1, length: 15),
            key: 'C',
            transposition: 2,
            transposeQualifier: TransposeQualifier.flats,
          ),
        ]),
      );
      expect(
        () => song.pitchChanges.add(const SongPitch()),
        throwsUnsupportedError,
      );
    });

    test('takes part in the equality of songs', () {
      const change = SongPitch(key: 'C', capo: 1);
      const song = Song(metadata: Metadata(), pitchChanges: [change]);
      const same = Song(
        metadata: Metadata(),
        pitchChanges: [SongPitch(key: 'C', capo: 1)],
      );
      expect(song, equals(same));
      expect(song.hashCode, equals(same.hashCode));
      expect(song, isNot(equals(const Song(metadata: Metadata()))));
    });
  });

  group('SongPitch.printedKey', () {
    test('uses the major keys with the fewest accidentals', () {
      const names = {
        1: 'Db', 2: 'D', 3: 'Eb', 4: 'E', 5: 'F', 6: 'F#', //
        7: 'G', 8: 'Ab', 9: 'A', 10: 'Bb', 11: 'B', //
      };
      expect(_printedKeys('C', names.keys), equals(names));
      expect(
        _printedKeys('C', [for (final n in names.keys) n - 12]).values,
        equals(names.values),
      );
    });

    test('uses the relative minor keys of those', () {
      const names = {
        1: 'Bbm', 2: 'Bm', 3: 'Cm', 4: 'C#m', 5: 'Dm', 6: 'D#m', //
        7: 'Em', 8: 'Fm', 9: 'F#m', 10: 'Gm', 11: 'G#m', //
      };
      expect(_printedKeys('Am', names.keys), equals(names));
      expect(
        _printedKeys('Am', [for (final n in names.keys) n - 12]).values,
        equals(names.values),
      );
    });

    test('names a mode by the scale that it shares', () {
      expect(_printedKey('D dorian', '1'), equals('Eb dorian'));
      expect(_printedKey('G mixolydian', '1'), equals('Ab mixolydian'));
      expect(_printedKey('E phrygian', '2'), equals('F# phrygian'));
      expect(_printedKey('F Lydian', '2'), equals('G Lydian'));
    });

    test('reads the ways to write a key', () {
      const names = {
        'Es': 'F',
        'C#': 'Eb',
        'Cb': 'Db',
        '[C]': 'D',
        'C major': 'D major',
        'A minor': 'B minor',
        'Amin': 'Bmin',
        'A-': 'B-',
        'CM': 'DM',
        'Es-Dur': 'F-Dur',
        'H-Moll': 'C#-Moll',
        'C/Am': 'D/Bm',
        'F#m7': 'G#m7',
      };
      expect(_upTwo(names.keys), equals(names));
    });

    test('keeps a key that it cannot read or does not move', () {
      expect(_printedKey('Chorus', '2'), equals('Chorus'));
      expect(_printedKey('D or E', '2'), equals('D or E'));
      expect(_printedKey('Ebm', '0'), equals('Ebm'));
      expect(_printedKey('Gb', '12'), equals('Gb'));
    });

    test('has its usual name whatever letter {transpose} has', () {
      // "Whether the transpose should always produce sharp chords"
      // (Keys_And_Transpositions) is about the chords.
      expect(_printedKey('C', '3s'), equals('Eb'));
      expect(_printedKey('C', '6f'), equals('F#'));
      expect(_printedKey('C', '6k'), equals('F#'));
    });
  });
}
