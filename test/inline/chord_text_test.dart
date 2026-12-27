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

/// [bracket] in C, moved by [semitones].
String _moved(String bracket, int semitones) => _inBracket(
      ChordPro.parseSong('{key: C}\n[$bracket]').transposed(semitones),
    );

String _inBracket(Song song) =>
    (song.sections.single.lines.single.tokens.single as ChordToken).raw;

/// What may stand before, between and after two chords of a bracket.
const _joints = [
  ('', ' ', ''), ('', '  ', ''), ('', '-', ''), ('', ' - ', ''), //
  ('', ',', ''), ('', ', ', ''), ('', '|', ''), ('', ' | ', ''), //
  ('', '||', ''), ('', '→', ''), ('', '←', ''), ('', '~', ''), //
  ('', '<', ''), ('', '>', ''), ('', '=', ''), ('', '&', ''), //
  ('', ';', ''), ('', ':', ''), ('', '–', ''), ('', '—', ''), //
  ('(', ')(', ')'), ('', '(', ')'), ('', ' (', ')'), ('(', ') (', ')'),
];

/// What [_chordsOf] gives when none of [brackets] has a chord.
Map<String, String> _allEmpty(Iterable<String> brackets) =>
    {for (final bracket in brackets) bracket: ''};

/// What is reported for [bracket].
List<DiagnosticCode> _codes(String bracket) => [
      for (final diagnostic in ChordPro.parse('[$bracket]').diagnostics)
        diagnostic.code,
    ];

/// Words of 40 letters that may be read as chords in many ways.
final Iterable<String> _wordsOfNotes = ['Ay', 'Hy', 'AyA', 'A+y', 'BaG']
    .map((part) => (part * 20).substring(0, 40));

const _parts = [
  'C', 'Am7', 'Eb', 'C6/9', 'G7(b9)', 'C/E', 'Am7/G', 'D/F#', 'Ab/C', //
  'C/E7', 'F#m7b5/E', 'G/x',
];

/// Every two of [_parts] at every one of [_joints], with their [names].
List<String> _pairs(String Function(String part) names) => [
      for (final (before, between, after) in _joints)
        for (final a in _parts)
          for (final b in _parts) '$before${names(a)}$between${names(b)}$after',
    ];

/// [chord] before each of [remarks], six semitones down.
List<String> _downSix(String chord, List<String> remarks) =>
    [for (final remark in remarks) _moved('$chord$remark', -6)];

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
        'Am D.C.': 'Am',
        'Hm D.S. al Coda': 'Hm',
        'Am CODA': 'Am',
        'riff Esaug': 'Esaug',
        'Cis Fm hold': 'Cis Fm',
        'G Am riff': 'G Am',
        'G C x2 Am riff': 'G C Am',
        'A-Dur Hm': 'A-Dur Hm',
        'Es As (hold)': 'Es As',
        'G7 Amen': 'G7',
        'G7 Capo3': 'G7',
        'Am Bridge': 'Am',
        'Am/riff': 'Am/riff',
      };
      expect(_chordsOf(brackets.keys), equals(brackets));
      expect(_bracket('Am riff').chord, equals(Chord.tryParse('Am')));
    });

    test('has the chords next to a numbered label', () {
      const brackets = {
        'Verse 1: Am': 'Am',
        'Verse 1: Am F': 'Am F',
        'Verse I: Am': 'Am',
        'Part 1 Hm': 'Hm',
        'Capo 2 Am': 'Am',
        'Capo 2: Cmaj7': 'Cmaj7',
        'F Am Verse 2': 'F Am',
        'Verse 1 - C6/9': 'C6/9',
        'Capo 2 C Am': 'C Am',
        'riff N.C. Am': 'Am',
      };
      expect(_chordsOf(brackets.keys), equals(brackets));
    });

    test('is empty for words, also when one could be a chord', () {
      final brackets = [
        'Chorus', 'D.C.', 'D.C. al Fine', 'D.S.', 'C stop', 'A tempo',
        'B section', //
        '(C stop)', 'B-Teil', 'Do it', 'Go back', 'As written', 'Halt hier', //
        'Verse A', 'Teil A/B', 'Part B2', 'x2', '...', '%{key}', '<b></b>',
        '()',
      ];
      expect(
        _chordsOf(brackets),
        equals(_allEmpty(brackets)),
      );
      expect(_bracket('C stop').chord, isNull);
    });

    test('is empty when a part looks like a chord but cannot be read', () {
      final brackets = [
        'D/F#G', 'Am/F#G', 'Am F#G', 'AmG', 'Am GC', 'F#m C•G', //
        'Am/Gx', 'Am/Bridge', 'C/E•A', 'Bb f#g', 'G7 riff!Am7', //
        'C6/9.A', 'Am riffBb', 'Bb Am7stop', 'Bb AmGriff', 'Bb Es hold',
        'Go to Am',
      ];
      expect(
        _chordsOf(brackets),
        equals(_allEmpty(brackets)),
      );
    });

    test('is empty when a bare letter next to a word may be a label', () {
      final brackets = [
        'E-Bow Hm', 'A-Teil: Hm', 'Hm Part-B', '(E-Bow Hm)', //
        'Verse A: Am F', 'A tempo Hm', 'Am C riff', 'Teil A/B Hm',
        'B2 – Part Hm', 'Am F Verse 2', 'A part 2 Hm',
      ];
      expect(
        _chordsOf(brackets),
        equals(_allEmpty(brackets)),
      );
      expect(_codes('Verse A: Am F'), equals([DiagnosticCode.unknownChord]));
    });

    test('is quick for words made of note letters', () {
      // Each more `Ay` once doubled the time: 2 s for one word of 40 letters.
      final source = _wordsOfNotes.map((word) => '[$word]').join('\n') * 20;
      final watch = Stopwatch()..start();
      ChordPro.parseSong(source);
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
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

    test('moves each chord of a bracket as if it stood alone', () {
      List<String> moved(int semitones) => _pairs((part) => part)
          .map((bracket) => _moved(bracket, semitones))
          .toList();

      expect(moved(2), equals(_pairs((part) => _moved(part, 2))));
      expect(moved(-6), equals(_pairs((part) => _moved(part, -6))));
    });

    test('names a bass from its chord also before a remark', () {
      const remarks = ['', ' x2', 'x2', ' 2x', ' %', '*', '.', ' (hold)'];
      expect(
        _downSix('D/F#', remarks),
        equals(remarks.map((remark) => 'G#/B#$remark')),
      );
      expect(
        _downSix('/F#', remarks),
        equals(remarks.map((remark) => '/B#$remark')),
      );
      // A chord over another one has a root of its own.
      expect(_moved('D/F#m7', -6), equals('G#/Cm7'));
    });

    test('moves a bracket again whose chord now looks like a letter', () {
      const brackets = [
        'Bb riff', '<b>Ab</b> hold (Eb)', 'D#/F# or C#', //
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
