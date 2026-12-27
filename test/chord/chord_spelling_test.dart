import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

// The rows below are written out by hand from music theory. Every row holds
// the same chords in another key, so each one is both a source and a target.

/// I ii iii IV V vi vii°, then bVII bIII bVI bII #iv°, then the dominants of
/// ii, iii, V and vi, then slash chords: I/3 IV/3 V/3, the dominant of vi over
/// its third, bVI/3 bIII/3 vi/7 and the dominant of V over its third.
const _major = {
  'C': 'C Dm Em F G Am Bdim Bb Eb Ab Db F#dim A7 B7 D7 E7 '
      'C/E F/A G/B E/G# Ab/C Eb/G Am/G D/F#',
  'Db': 'Db Ebm Fm Gb Ab Bbm Cdim Cb Fb A D Gdim Bb7 C7 Eb7 F7 '
      'Db/F Gb/Bb Ab/C F/A A/C# Fb/Ab Bbm/Ab Eb/G',
  'D': 'D Em F#m G A Bm C#dim C F Bb Eb G#dim B7 C#7 E7 F#7 '
      'D/F# G/B A/C# F#/A# Bb/D F/A Bm/A E/G#',
  'Eb': 'Eb Fm Gm Ab Bb Cm Ddim Db Gb Cb Fb Adim C7 D7 F7 G7 '
      'Eb/G Ab/C Bb/D G/B Cb/Eb Gb/Bb Cm/Bb F/A',
  'E': 'E F#m G#m A B C#m D#dim D G C F A#dim C#7 D#7 F#7 G#7 '
      'E/G# A/C# B/D# G#/B# C/E G/B C#m/B F#/A#',
  'F': 'F Gm Am Bb C Dm Edim Eb Ab Db Gb Bdim D7 E7 G7 A7 '
      'F/A Bb/D C/E A/C# Db/F Ab/C Dm/C G/B',
  'F#': 'F# G#m A#m B C# D#m E#dim E A D G B#dim D#7 F7 G#7 A#7 '
      'F#/A# B/D# C#/E# A#/D D/F# A/C# D#m/C# G#/B#',
  'G': 'G Am Bm C D Em F#dim F Bb Eb Ab C#dim E7 F#7 A7 B7 '
      'G/B C/E D/F# B/D# Eb/G Bb/D Em/D A/C#',
  'Ab': 'Ab Bbm Cm Db Eb Fm Gdim Gb Cb Fb A Ddim F7 G7 Bb7 C7 '
      'Ab/C Db/F Eb/G C/E Fb/Ab Cb/Eb Fm/Eb Bb/D',
  'A': 'A Bm C#m D E F#m G#dim G C F Bb D#dim F#7 G#7 B7 C#7 '
      'A/C# D/F# E/G# C#/E# F/A C/E F#m/E B/D#',
  'Bb': 'Bb Cm Dm Eb F Gm Adim Ab Db Gb Cb Edim G7 A7 C7 D7 '
      'Bb/D Eb/G F/A D/F# Gb/Bb Db/F Gm/F C/E',
  'B': 'B C#m D#m E F# G#m A#dim A D G C E#dim G#7 A#7 C#7 D#7 '
      'B/D# E/G# F#/A# D#/G G/B D/F# G#m/F# C#/E#',
};

/// i ii° III iv v V7 VI VII vii° vi°, then bII #iv°, then slash chords: i/7
/// i/3 V/3 IV/3, then IV, the dominant of V, I, I/3 and i over the raised 7th.
const _minor = {
  'Am': 'Am Bdim C Dm Em E7 F G G#dim F#dim Bb D#dim '
      'Am/G Am/C E/G# D/F# D B7 A A/C# Am/G#',
  'Bbm': 'Bbm Cdim Db Ebm Fm F7 Gb Ab Adim Gdim Cb Edim '
      'Bbm/Ab Bbm/Db F/A Eb/G Eb C7 Bb Bb/D Bbm/A',
  'Bm': 'Bm C#dim D Em F#m F#7 G A A#dim G#dim C E#dim '
      'Bm/A Bm/D F#/A# E/G# E C#7 B B/D# Bm/A#',
  'Cm': 'Cm Ddim Eb Fm Gm G7 Ab Bb Bdim Adim Db F#dim '
      'Cm/Bb Cm/Eb G/B F/A F D7 C C/E Cm/B',
  'C#m': 'C#m D#dim E F#m G#m G#7 A B B#dim A#dim D Gdim '
      'C#m/B C#m/E G#/B# F#/A# F# D#7 C# C#/E# C#m/B#',
  'Dm': 'Dm Edim F Gm Am A7 Bb C C#dim Bdim Eb G#dim '
      'Dm/C Dm/F A/C# G/B G E7 D D/F# Dm/C#',
  'D#m': 'D#m E#dim F# G#m A#m A#7 B C# Ddim B#dim E Adim '
      'D#m/C# D#m/F# A#/D G#/B# G# F7 D# D#/G D#m/D',
  'Em': 'Em F#dim G Am Bm B7 C D D#dim C#dim F A#dim '
      'Em/D Em/G B/D# A/C# A F#7 E E/G# Em/D#',
  'Fm': 'Fm Gdim Ab Bbm Cm C7 Db Eb Edim Ddim Gb Bdim '
      'Fm/Eb Fm/Ab C/E Bb/D Bb G7 F F/A Fm/E',
  'F#m': 'F#m G#dim A Bm C#m C#7 D E E#dim D#dim G B#dim '
      'F#m/E F#m/A C#/E# B/D# B G#7 F# F#/A# F#m/E#',
  'Gm': 'Gm Adim Bb Cm Dm D7 Eb F F#dim Edim Ab C#dim '
      'Gm/F Gm/Bb D/F# C/E C A7 G G/B Gm/F#',
  'G#m': 'G#m A#dim B C#m D#m D#7 E F# Gdim E#dim A Ddim '
      'G#m/F# G#m/B D#/G C#/E# C# A#7 G# G#/B# G#m/G',
};

/// Keys that a song may be written in, but that no transposition ends in.
const _writtenMajor = {
  'Gb': 'Gb Abm Bbm Cb Db Ebm Fdim Fb A D G Cdim Eb7 F7 Ab7 Bb7 '
      'Gb/Bb Cb/Eb Db/F Bb/D D/F# A/C# Ebm/Db Ab/C',
  'C#': 'C# D#m E#m F# G# A#m B#dim B E A D Gdim A#7 B#7 D#7 E#7 '
      'C#/E# F#/A# G#/B# E#/A A/C# E/G# A#m/G# D#/G',
  'Es': 'Es Fm Gm As Bes Cm Ddim Des Ges Ces Fes Adim C7 D7 F7 G7 '
      'Es/G As/C Bes/D G/B Ces/Es Ges/Bes Cm/Bes F/A',
};
const _writtenMinor = {
  'Ebm': 'Ebm Fdim Gb Abm Bbm Bb7 Cb Db Ddim Cdim Fb Adim '
      'Ebm/Db Ebm/Gb Bb/D Ab/C Ab F7 Eb Eb/G Ebm/D',
  'Abm': 'Abm Bbdim Cb Dbm Ebm Eb7 Fb Gb Gdim Fdim A Ddim '
      'Abm/Gb Abm/Cb Eb/G Db/F Db Bb7 Ab Ab/C Abm/G',
  'am': 'Am Bdim C Dm Em E7 F G G#dim F#dim Bb D#dim '
      'Am/G Am/C E/G# D/F# D B7 A A/C# Am/G#',
};

/// Semitones above C of the keys in the tables.
const _tonics = {
  'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3, 'Es': 3, 'E': 4, //
  'F': 5, 'F#': 6, 'Gb': 6, 'G': 7, 'G#': 8, 'Ab': 8, 'A': 9, 'a': 9, //
  'Bb': 10, 'B': 11, //
};

int _tonic(String key) => _tonics[key.replaceFirst(RegExp(r'm$'), '')]!;

/// Moves the chords of [row] from [key] and joins them again.
String _moved(String row, int semitones, String key) => row
    .split(' ')
    .map((name) => Chord.tryParse(name)!.transpose(semitones, key: key).raw)
    .join(' ');

/// Moves each row of [sources] into each key of [targets], both up and down,
/// and lists the rows that come out with another name in them.
List<String> _wrongNames(
  Map<String, String> sources,
  Map<String, String> targets,
) =>
    [
      for (final MapEntry(key: from, value: row) in sources.entries)
        for (final MapEntry(key: to, value: expected) in targets.entries)
          for (final semitones in _shifts(from, to))
            if (_moved(row, semitones, from) case final moved
                when moved != expected)
              '$from to $to ($semitones):\n  $moved\n  $expected\n',
    ];

/// The ways up and down from one key to another, none if they are the same.
List<int> _shifts(String from, String to) {
  final up = (_tonic(to) - _tonic(from)) % 12;
  return up == 0 ? const [] : [up, up - 12];
}

/// The rows that a transposition by nothing or by an octave changes.
List<String> _changedInPlace(Map<String, String> rows) => [
      for (final MapEntry(:key, value: row) in rows.entries)
        for (final semitones in [0, 12, -12])
          if (_moved(row, semitones, key) != row) '$key $semitones',
    ];

void main() {
  group('Chord.transpose with a key', () {
    test('names the chords of every major key in every other', () {
      expect(_wrongNames(_major, _major), isEmpty);
    });

    test('names the chords of every minor key in every other', () {
      expect(_wrongNames(_minor, _minor), isEmpty);
    });

    test('reads keys with six and more accidentals', () {
      expect(_wrongNames(_writtenMajor, _major), isEmpty);
      expect(_wrongNames(_writtenMinor, _minor), isEmpty);
    });

    test('changes no name when the pitch stays', () {
      expect(_changedInPlace(_major), isEmpty);
      expect(_changedInPlace(_minor), isEmpty);
      expect(_changedInPlace(_writtenMajor), isEmpty);
      expect(_changedInPlace(_writtenMinor), isEmpty);
    });

    test('names a note of the scale well when the source did not', () {
      // Flat keys that are written with sharps only.
      expect(_moved('F A# C D#m', 2, 'F'), equals('G C D Fm'));
      expect(_moved('D# G# A# Cm', 2, 'Eb'), equals('F Bb C Dm'));
    });

    test('keeps the sharp or flat of a note outside the scale', () {
      expect(
        _moved('C#dim Dbmaj7 D#dim Eb', 2, 'C'),
        equals('D#dim Ebmaj7 E#dim F'),
      );
      expect(_moved('G# A#', 2, 'C'), equals('A# C'));
    });

    test('reads B, E, C and F where Cb, Fb, B# and E# are meant', () {
      // bVII, bIII, bVI and bII, as people write them in flat keys.
      const borrowed = {
        'Db': 'B E A D',
        'Ab': 'Gb B E A',
        'Eb': 'Db Gb B E',
        'Bb': 'Ab Db Gb B',
        'Gb': 'E A D G',
      };
      expect(
        {
          for (final MapEntry(:key, value: row) in borrowed.entries)
            _moved(row, -_tonic(key), key),
        },
        equals({'Bb Eb Ab Db'}),
      );
      expect(_moved('B7 Bbm', -1, 'Bbm'), equals('Bb7 Am'));
      expect(_moved('E7 Ebm', -6, 'Ebm'), equals('Bb7 Am'));
      // The chord on the raised fourth, and one that leads down.
      expect(_moved('Cm7b5 C7', 6, 'F#'), equals('F#m7b5 Gb7'));
      expect(_moved('Fdim', 1, 'B'), equals('F#dim'));
      expect(_moved('Cdim Edim', 3, 'A'), equals('Ebdim Gdim'));
      expect(_moved('Edim', -1, 'Db'), equals('D#dim'));
    });

    test('names the bass from its chord', () {
      expect(
        _moved('C/F# C/Gb C+/G# C/Bb F/G', 2, 'C'),
        equals('D/G# D/Ab D+/A# D/C G/A'),
      );
      expect(_moved('/B /Bb /F#', 5, 'C'), equals('/E /Eb /B'));
    });

    test('names the chords of a mode by its scale', () {
      expect(_moved('Dm G Am C', 1, 'D dorian'), equals('Ebm Ab Bbm Db'));
      expect(_moved('G F C', 1, 'G mixolydian'), equals('Ab Gb Db'));
    });

    test('takes an explicit preference to the letter', () {
      final chord = Chord.tryParse('Ab/C')!;
      expect(
        chord
            .transpose(1, key: 'C', accidentals: AccidentalPreference.flats)
            .raw,
        equals('A/Db'),
      );
      expect(
        chord
            .transpose(2, key: 'C', accidentals: AccidentalPreference.sharps)
            .raw,
        equals('A#/D'),
      );
    });

    test('uses the common key instead of a preference when asked to', () {
      final chord = Chord.tryParse('G')!;
      String move(int semitones, {required bool forceCommonKeys}) => chord
          .transpose(
            semitones,
            key: 'C',
            accidentals: AccidentalPreference.sharps,
            forceCommonKeys: forceCommonKeys,
          )
          .raw;
      expect(move(3, forceCommonKeys: false), equals('A#'));
      expect(move(3, forceCommonKeys: true), equals('Bb'));
      expect(move(6, forceCommonKeys: true), equals('C#'));
    });
  });

  group('Chord.transpose without a key', () {
    test('writes sharps up and flats down', () {
      // directives-transpose: "a positive value will use sharps, while a
      // negative value will use flats".
      final chord = Chord.tryParse('E')!;
      expect(chord.transpose(2).raw, equals('F#'));
      expect(chord.transpose(-10).raw, equals('Gb'));
    });

    test('names the bass from its chord', () {
      const chords = {
        'Gm/Bb': 'Cm/Eb',
        'D/F#': 'G/B',
        'E/G#': 'A/C#',
        'Am/G#': 'Dm/C#',
      };
      expect(
        {
          for (final name in chords.keys)
            name: Chord.tryParse(name)!.transpose(5).raw,
        },
        equals(chords),
      );
    });

    test('returns the same chord for no semitones', () {
      final chord = Chord.tryParse('Bbm7/Es')!;
      expect(chord.transpose(0), same(chord));
      expect(chord.transpose(12), same(chord));
      expect(chord.transpose(0, forceCommonKeys: true), same(chord));
      expect(chord.transpose(0, key: 'free'), same(chord));
    });
  });
}
