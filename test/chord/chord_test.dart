import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

/// What [read] gives for the chord of each name in [names].
Map<String, T> _forEach<T>(
  Iterable<String> names,
  T Function(Chord chord) read,
) =>
    {for (final name in names) name: read(Chord.tryParse(name)!)};

void main() {
  group('Chord.tryParse', () {
    test('parses a plain letter chord', () {
      final c = Chord.tryParse('C')!;
      expect(c.system, ChordSystem.letter);
      expect(c.root, 'C');
      expect(c.quality, isNull);
      expect(c.bass, isNull);
    });

    test('parses a minor chord with accidental', () {
      final c = Chord.tryParse('F#m')!;
      expect(c.root, 'F#');
      expect(c.quality, 'm');
    });

    test('parses slash chord with bass note', () {
      final c = Chord.tryParse('G/B')!;
      expect(c.root, 'G');
      expect(c.bass?.root, 'B');
    });

    test('captures extensions verbatim', () {
      final c = Chord.tryParse('Cmaj7')!;
      expect(c.root, 'C');
      expect(c.quality, 'maj');
      expect(c.extension, '7');
    });

    test('parses Nashville numeric chord', () {
      final c = Chord.tryParse('4m')!;
      expect(c.system, ChordSystem.nashville);
      expect(c.root, '4');
      expect(c.quality, 'm');
    });

    test('parses Roman numeral chord', () {
      final c = Chord.tryParse('IV')!;
      expect(c.system, ChordSystem.roman);
      expect(c.root, 'IV');
    });

    test('returns null for empty input', () {
      expect(Chord.tryParse(''), isNull);
    });

    test('returns null for non-chord garbage', () {
      expect(Chord.tryParse('?@!'), isNull);
    });

    test('accepts the German H letter root', () {
      final c = Chord.tryParse('Hm')!;
      expect(c.system, ChordSystem.letter);
      expect(c.root, 'H');
      expect(c.quality, 'm');
    });

    test('accepts unicode flat and sharp accidentals', () {
      final flat = Chord.tryParse('B♭maj7')!;
      expect(flat.root, 'B♭');
      expect(flat.quality, 'maj');
      final sharp = Chord.tryParse('F♯m')!;
      expect(sharp.root, 'F♯');
      expect(sharp.quality, 'm');
    });

    test('accepts mi/min/- as minor qualities', () {
      expect(Chord.tryParse('Cmi')!.quality, 'mi');
      expect(Chord.tryParse('C-')!.quality, '-');
    });

    test('parses half-diminished and diminished glyph qualities', () {
      expect(Chord.tryParse('Bø7')!.quality, 'ø');
      expect(Chord.tryParse('C°')!.quality, '°');
    });

    test('parses spec chord qualifiers `^`, `h`, `0`', () {
      // `^` is the spec-defined alternate for `maj`.
      expect(Chord.tryParse('C^7')!.quality, '^');
      expect(Chord.tryParse('C^7')!.extension, '7');
      // `h` is half-diminished.
      expect(Chord.tryParse('Bh7')!.quality, 'h');
      // `0` (literal zero) is diminished.
      expect(Chord.tryParse('C0')!.quality, '0');
    });

    test('parses `+` as augmented quality (spec alternate for `aug`)', () {
      // `+` is the spec-defined alternate for `aug`.
      final c = Chord.tryParse('C+')!;
      expect(c.root, 'C');
      expect(c.quality, '+');
      expect(c.extension, isNull);
      // With extension.
      final c7 = Chord.tryParse('C+7')!;
      expect(c7.root, 'C');
      expect(c7.quality, '+');
      expect(c7.extension, '7');
    });

    test('reads Dutch note names as roots and basses', () {
      expect(
        Chord.tryParse('Esm7/Bes'),
        equals(
          const Chord(
            system: ChordSystem.letter,
            root: 'Es',
            quality: 'm',
            extension: '7',
            bass: Chord(system: ChordSystem.letter, root: 'Bes', raw: 'Bes'),
            raw: 'Esm7/Bes',
          ),
        ),
      );
    });

    test('tells A and E with sus from As and Es', () {
      final chords = {
        'Asus4': ('A', 'sus4'),
        'Esus4': ('E', 'sus4'),
        'Assus4': ('As', 'sus4'),
        'Essus4': ('Es', 'sus4'),
        'As': ('As', null),
        'Es7': ('Es', null),
      };
      expect(
        _forEach(chords.keys, (chord) => (chord.root, chord.quality)),
        equals(chords),
      );
    });

    test('gives an altered degree to the extension, not to the root', () {
      final chords = {
        'Bbb5': ('Bb', 'b5'),
        'F##11': ('F#', '#11'),
        'Bbb': ('Bbb', null),
        'Bbb7': ('Bbb', '7'),
        'Cb5': ('Cb', '5'),
      };
      expect(
        _forEach(chords.keys, (chord) => (chord.root, chord.extension)),
        equals(chords),
      );
    });

    test('reads ma as major and o as diminished', () {
      final chords = {
        'Cma7': ('ma', '7'),
        'Cmadd9': ('m', 'add9'),
        'Co7': ('o', '7'),
        'Comit5': (null, 'omit5'),
        'Cminor': ('minor', null),
      };
      expect(
        _forEach(chords.keys, (chord) => (chord.quality, chord.extension)),
        equals(chords),
      );
    });

    test('parses a bass without a chord as rootless', () {
      final chord = Chord.tryParse('/B');
      expect(
        chord,
        equals(
          const Chord(
            system: ChordSystem.letter,
            root: '',
            bass: Chord(system: ChordSystem.letter, root: 'B', raw: 'B'),
            raw: '/B',
          ),
        ),
      );
      expect(chord!.isRootless, isTrue);
      expect(Chord.tryParse('G/B')!.isRootless, isFalse);
    });

    test('returns null for a slash without a note', () {
      const names = ['/', '/x', '/3', '/9', '/Am', '//'];
      expect(names.map(Chord.tryParse), everyElement(isNull));
    });

    test('takes the bass from the last slash', () {
      final chord = Chord.tryParse('C6/9/G')!;
      expect(chord.extension, equals('6/9'));
      expect(chord.bass?.root, equals('G'));
      final plain = Chord.tryParse('C6/9')!;
      expect(plain.extension, equals('6/9'));
      expect(plain.bass, isNull);
    });

    test('keeps a slash part that is no note, unless a chord is in it', () {
      const chords = {
        'C/x': (null, 'C/x'),
        'C/9': (null, 'C/9'),
        'C/2': (null, 'C/2'),
        'Am7/riff': (null, 'Am7/riff'),
      };
      expect(
        _forEach(chords.keys, (chord) => (chord.bass, chord.raw)),
        equals(chords),
      );
      // Moving only the first chord of these would be wrong.
      const several = ['C/G/E', 'C/G D', 'C/x/G', 'A/B section'];
      expect(several.map(Chord.tryParse), everyElement(isNull));
    });

    test('accepts a lower case bass', () {
      expect(Chord.tryParse('C/g')!.bass?.root, equals('g'));
      expect(Chord.tryParse('Gm/bb')!.bass?.root, equals('bb'));
    });

    test('parses NC as a no-chord marker', () {
      final c = Chord.tryParse('NC')!;
      expect(c.root, 'NC');
      expect(c.raw, 'NC');
    });
  });

  group('Chord notation systems', () {
    test('a flat Nashville root is Nashville, not a letter chord', () {
      // `b7` is the flat seventh degree. The leading `b` also starts a
      // notes-mode lowercase root, so the system has to come from the
      // branch that matched rather than from the root text.
      for (final raw in ['b1', 'b3', 'b7']) {
        final c = Chord.tryParse(raw);
        expect(c, isNotNull, reason: raw);
        expect(c!.system, ChordSystem.nashville, reason: raw);
        expect(c.root, raw, reason: raw);
      }
    });

    test('a sharp Nashville root is Nashville', () {
      final c = Chord.tryParse('#4')!;
      expect(c.system, ChordSystem.nashville);
      expect(c.root, '#4');
    });

    test('a Roman numeral may start with an accidental', () {
      const chords = {
        'bVII': (ChordSystem.roman, 'bVII'),
        '#iv': (ChordSystem.roman, '#iv'),
        '♭III': (ChordSystem.roman, '♭III'),
      };
      expect(
        _forEach(chords.keys, (chord) => (chord.system, chord.root)),
        equals(chords),
      );
      expect(
        Chord.tryParse('bVII', notesMode: true)!.system,
        equals(ChordSystem.roman),
      );
    });

    test('a Roman numeral ends where the number ends', () {
      final chord = Chord.tryParse('viio7')!;
      expect(chord.root, equals('vii'));
      expect(chord.quality, equals('o'));
      expect(Chord.tryParse('IVI'), isNull);
      expect(Chord.tryParse('V7/V')!.bass?.root, equals('V'));
    });

    test('notes mode makes a lowercase root a letter chord', () {
      final c = Chord.tryParse('b7', notesMode: true)!;
      expect(c.system, ChordSystem.letter);
      expect(c.root, 'b');
      expect(c.extension, '7');
      final flat = Chord.tryParse('bb', notesMode: true)!;
      expect(flat.system, ChordSystem.letter);
      expect(flat.root, 'bb');
    });

    test('a lowercase root is not a chord outside notes mode', () {
      expect(Chord.tryParse('c'), isNull);
      expect(Chord.tryParse('bb'), isNull);
    });

    test('Nashville and Roman chords pass through transposition', () {
      expect(Chord.tryParse('b7')!.transpose(2).raw, 'b7');
      expect(Chord.tryParse('IV')!.transpose(2).raw, 'IV');
    });
  });

  group('transposeRoot', () {
    test('accepts Unicode accidentals on input', () {
      expect(transposeRoot('B♭', 2), 'C');
      expect(transposeRoot('F♯', 1), 'G');
    });

    test('accepts German H as B natural', () {
      expect(transposeRoot('H', 1), 'C');
    });

    test('spells with flats on request', () {
      expect(
        transposeRoot('C', 1, accidentals: AccidentalPreference.flats),
        'Db',
      );
    });

    test('wraps negative shifts', () {
      expect(transposeRoot('C', -1), 'B');
      expect(transposeRoot('C', -13), 'B');
    });

    test('returns null for an unrecognised root', () {
      expect(transposeRoot('Bis', 1), isNull);
      expect(transposeRoot('zz', 1), isNull);
    });

    test('forceCommonKeys substitutes the awkward sharp keys', () {
      expect(transposeRoot('C', 1, forceCommonKeys: true), 'Db');
      expect(transposeRoot('C', 3, forceCommonKeys: true), 'Eb');
      expect(transposeRoot('C', 8, forceCommonKeys: true), 'Ab');
      expect(transposeRoot('C', 10, forceCommonKeys: true), 'Bb');
      // A root that is already easy is left alone.
      expect(transposeRoot('C', 2, forceCommonKeys: true), 'D');
      // So is one that does not move, unless it is awkward.
      expect(transposeRoot('Es', 0, forceCommonKeys: true), 'Es');
      expect(transposeRoot('Dis', 0, forceCommonKeys: true), 'Eb');
    });
  });

  group('Chord.transpose', () {
    test('shifts a sharp letter chord up by semitones', () {
      final c = Chord.tryParse('Cmaj7')!.transpose(2);
      expect(c.root, 'D');
      expect(c.raw, 'Dmaj7');
    });

    test('wraps around the octave', () {
      final c = Chord.tryParse('B')!.transpose(1);
      expect(c.root, 'C');
    });

    test('honours flat preference when requested', () {
      final c = Chord.tryParse('C')!
          .transpose(1, accidentals: AccidentalPreference.flats);
      expect(c.root, 'Db');
    });

    test('transposes the bass note too', () {
      final c = Chord.tryParse('G/B')!.transpose(2);
      expect(c.root, 'A');
      expect(c.bass?.root, 'C#');
      expect(c.raw, 'A/C#');
    });

    test('keeps an unparseable bass verbatim', () {
      final c = Chord.tryParse('C/x')!.transpose(2);
      expect(
        c,
        const Chord(system: ChordSystem.letter, root: 'D', raw: 'D/x'),
      );
    });

    test('leaves Nashville chords unchanged', () {
      final c = Chord.tryParse('4m')!.transpose(3);
      expect(c.raw, '4m');
    });

    test('leaves Roman chords unchanged', () {
      final c = Chord.tryParse('IV')!.transpose(3);
      expect(c.raw, 'IV');
    });

    test('treats German H as B for transposition', () {
      final c = Chord.tryParse('H')!.transpose(1);
      expect(c.root, 'C');
    });

    test('moves a Dutch name to its pitch', () {
      final chords = {
        'Es': 'F',
        'Bes7': 'C7',
        'C/Es': 'D/F',
        'Esm7': 'Fm7',
        'Fis/Ais': 'G#/B#',
        'Asus4': 'Bsus4',
        'Esus4': 'F#sus4',
      };
      expect(
        _forEach(chords.keys, (chord) => chord.transpose(2).raw),
        equals(chords),
      );
    });

    test('moves a rootless chord by its bass', () {
      final chord = Chord.tryParse('/B')!.transpose(2);
      expect(chord, equals(Chord.tryParse('/C#')));
    });

    test('moves a lower case bass and keeps its case', () {
      expect(Chord.tryParse('C/g')!.transpose(2).raw, equals('D/a'));
      expect(Chord.tryParse('C/g')!.transpose(1).raw, equals('C#/g#'));
    });

    test('keeps a lower case root of notes mode in lower case', () {
      final chord = Chord.tryParse('f', notesMode: true)!;
      expect(chord.transpose(2).raw, equals('g'));
    });

    test('separates an altered degree that would join the new root', () {
      expect(Chord.tryParse('Bbb5')!.transpose(2).raw, equals('C(b5)'));
      expect(Chord.tryParse('C#b5')!.transpose(1).raw, equals('D(b5)'));
      expect(Chord.tryParse('Bbb5')!.transpose(3).raw, equals('C#b5'));
      final flat = Chord.tryParse('Bbb5')!
          .transpose(3, accidentals: AccidentalPreference.flats);
      expect(flat.raw, equals('Dbb5'));
    });

    test('keeps a no-chord marker', () {
      const markers = {'NC': 'NC', 'N.C.': 'N.C.', 'N.C': 'N.C'};
      expect(
        _forEach(markers.keys, (chord) => chord.transpose(2).raw),
        equals(markers),
      );
    });

    test('keeps a hand-made chord whose raw does not match its parts', () {
      const chord = Chord(system: ChordSystem.letter, root: 'C', raw: 'x');
      expect(chord.transpose(2).raw, equals('D'));
    });

    test('accepts unicode-accidental roots when transposing', () {
      final c = Chord.tryParse('F♯m')!.transpose(2);
      expect(c.root, 'G#');
    });
  });
}
