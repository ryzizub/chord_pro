import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

ChordToken _bracket(String text, {bool notesMode = false}) =>
    ChordPro.parseSong('[$text]', notesMode: notesMode)
        .sections
        .single
        .lines
        .single
        .tokens
        .single as ChordToken;

/// The names of the chords in each of [brackets].
Map<String, String> _chordsOf(Iterable<String> brackets) => {
      for (final bracket in brackets)
        bracket: _bracket(bracket).chords.map((chord) => chord.raw).join(' '),
    };

/// Each of [brackets] two semitones higher.
Map<String, String> _upTwo(Iterable<String> brackets) => {
      for (final bracket in brackets)
        bracket: _inBracket(ChordPro.parseSong('[$bracket]').transposed(2)),
    };

String _inBracket(Song song) =>
    (song.sections.single.lines.single.tokens.single as ChordToken).raw;

void main() {
  group('ChordToken.chords', () {
    test('has the chord of a plain bracket', () {
      final token = _bracket('Am7');
      expect(token.chords, equals([Chord.tryParse('Am7')]));
      expect(token.chord, equals(token.chords.single));
    });

    test('has the chord inside markup and parentheses', () {
      const brackets = {
        '(C)': 'C',
        '((G7))': 'G7',
        '(C(b5))': 'C(b5)',
        '<b>C</b>': 'C',
        '<span color="C">Daug</span>': 'Daug',
        '<b>(G/B)</b>': 'G/B',
        '(<i>F#m</i>)': 'F#m',
      };
      expect(_chordsOf(brackets.keys), equals(brackets));
      final token = _bracket('<b>(G/B)</b>');
      expect(token.chord, equals(Chord.tryParse('G/B')));
      expect(token.raw, equals('<b>(G/B)</b>'));
    });

    test('has every chord of a bracket with more than one', () {
      const brackets = {
        'G C': 'G C',
        'C-G': 'C G',
        'C - G7/B, Am': 'C G7/B Am',
        'Am|F|C': 'Am F C',
        'C/G/E': 'C/G E',
        'C/G D': 'C/G D',
        'C-7-F7': 'C-7 F7',
        'G(C/E)': 'G C/E',
        'G (C)': 'G C',
        'C7(b9) F': 'C7(b9) F',
        '<b>G</b> <i>C</i>': 'G C',
        'G C x2': 'G C',
        'Am (or C)': 'Am C',
        'Intro: G Am C': 'G Am C',
      };
      expect(_chordsOf(brackets.keys), equals(brackets));
      expect(_bracket('G C').chord, isNull);
    });

    test('has a chord that cannot be a word next to one', () {
      const brackets = {
        'Am riff': 'Am',
        'riff (F#m)': 'F#m',
        'G7 hold': 'G7',
        'Bb solo': 'Bb',
        'D/F# ring': 'D/F#',
        'C/G ring': 'C/G',
        'F/Eb ring': 'F/Eb',
        'ring C^': 'C^',
      };
      expect(_chordsOf(brackets.keys), equals(brackets));
      expect(_bracket('Am riff').chord, equals(Chord.tryParse('Am')));
    });

    test('is empty for words, also when one could be a chord', () {
      final brackets = [
        'Chorus', 'D.C.', 'D.C. al Fine', 'C stop', 'A tempo', 'B section', //
        '(C stop)', 'B-Teil', 'Do it', 'Go back', 'As written', 'Halt hier', //
        'Verse A', 'Teil A/B', 'Part B2', 'x2', '...', '%{key}', '<b></b>',
        '()',
      ];
      expect(
        _chordsOf(brackets),
        equals({for (final bracket in brackets) bracket: ''}),
      );
      expect(_bracket('C stop').chord, isNull);
    });

    test('is empty for a name that markup splits', () {
      // chordpro-markup: "Markup in chords is supported, provided the chord
      // name is not split by markup."
      expect(_bracket('D<sup>aug</sup>').chords, isEmpty);
      expect(_bracket('D<sup>aug</sup>').chord, isNull);
      expect(_bracket('<b>G</b>7 C').chords, isEmpty);
    });

    test('has the lower case roots of notes mode', () {
      final token = _bracket('c (d) e', notesMode: true);
      expect(token.chords.map((chord) => chord.root), equals(['c', 'd', 'e']));
      expect(_bracket('b(b5)', notesMode: true).chord?.root, equals('b'));
    });

    test('takes part in the equality of tokens', () {
      const span = SourceSpan(line: 1, column: 1, length: 5);
      final c = Chord.tryParse('C')!;
      final one = ChordToken(raw: 'C C', chord: null, chords: [c], span: span);
      expect(one, isNot(const ChordToken(raw: 'C C', chord: null, span: span)));
      expect(
        one,
        equals(ChordToken(raw: 'C C', chord: null, chords: [c], span: span)),
      );
      expect(ChordToken(raw: 'C', chord: c, span: span).chords, equals([c]));
    });
  });

  group('Song.transposed', () {
    test('moves chords inside markup and parentheses', () {
      const brackets = {
        '(C)': '(D)',
        '<b>C</b>': '<b>D</b>',
        '<span color="C">C</span>': '<span color="C">D</span>',
        '<b>(G/B)</b>': '<b>(A/C#)</b>',
        'D<sup>aug</sup>': 'D<sup>aug</sup>',
      };
      expect(_upTwo(brackets.keys), equals(brackets));
    });

    test('moves every chord of a bracket and keeps the rest', () {
      const brackets = {
        'G C': 'A D',
        'C - G7/B,  Am': 'D - A7/C#,  Bm',
        'C/G/E': 'D/A/F#',
        'G(C/E) x2': 'A(D/F#) x2',
        'G (hold)': 'A (hold)',
        '(Chorus) C': '(Chorus) D',
        'Am riff': 'Bm riff',
        'Intro: G Am C': 'Intro: A Bm D',
        'C stop': 'C stop',
        'A tempo': 'A tempo',
        '1 4 5': '1 4 5',
      };
      expect(_upTwo(brackets.keys), equals(brackets));
    });

    test('moves a bracket again whose chord now looks like a letter', () {
      const brackets = [
        'Bb riff', '<b>Ab</b> hold (Eb)', 'D#/F# or C#', 'Do Am Do play', //
        'G C x2', 'C/G/E', '1 4 5', 'I IV',
      ];
      for (final bracket in brackets) {
        final song = ChordPro.parseSong('{key: C}\n[$bracket]');
        var moved = song;
        for (var i = 0; i < 12; i++) {
          moved = moved.transposed(1);
        }
        expect(
          _inBracket(moved.transposed(0)).replaceAll(RegExp('[A-G][#b]?'), '_'),
          equals(bracket.replaceAll(RegExp('[A-G][#b]?'), '_')),
        );
      }
      final song = ChordPro.parseSong('[Bb riff]');
      expect(
        _inBracket(song.transposed(1).transposed(1)),
        equals('C riff'),
      );
    });

    test('moves a token whose text is not its chord', () {
      const span = SourceSpan(line: 1, column: 1, length: 1);
      final token = ChordToken(
        raw: 'tonic',
        chord: Chord.tryParse('C'),
        span: span,
      );
      final song = Song(
        metadata: const Metadata(),
        sections: [
          Section(
            kind: SectionKind.loose,
            lines: [
              Line(tokens: [token], span: span),
            ],
            span: span,
          ),
        ],
      );
      expect(_inBracket(song.transposed(2)), equals('D'));
    });

    test('moves the lower case roots of notes mode', () {
      final song = ChordPro.parseSong('[(c) e G]', notesMode: true);
      expect(_inBracket(song.transposed(2)), equals('(d) f# A'));
    });
  });
}
