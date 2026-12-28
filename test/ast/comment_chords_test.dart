import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

Line _comment(String source) => ChordPro.parseSong(source)
    .sections
    .single
    .lines
    .firstWhere((line) => line.isComment);

/// The text of the one comment of [source] after a transposition.
String? _moved(String source, int semitones) => ChordPro.parseSong(source)
    .transposed(semitones)
    .sections
    .single
    .lines
    .single
    .comment;

void main() {
  group('Line.tokens of a comment', () {
    test('has the text and the chords', () {
      final line = _comment('{comment: Intro [C] and [*Riff]}');
      expect(line.comment, equals('Intro [C] and [*Riff]'));
      expect(
        line.tokens,
        equals([
          const TextToken(
            text: 'Intro ',
            span: SourceSpan(line: 1, column: 11, length: 6),
          ),
          ChordToken(
            raw: 'C',
            chord: Chord.tryParse('C'),
            span: const SourceSpan(line: 1, column: 17, length: 3),
          ),
          const TextToken(
            text: ' and ',
            span: SourceSpan(line: 1, column: 20, length: 5),
          ),
          const AnnotationToken(
            text: 'Riff',
            span: SourceSpan(line: 1, column: 25, length: 7),
          ),
        ]),
      );
    });

    test('has the columns of a value that repeats the directive name', () {
      final line = _comment('  {c c [C]}');
      expect(
        line.tokens.map((token) => token.span.column),
        equals([6, 8]),
      );
    });

    test('has the columns of a value after a colon before the name', () {
      // The format ignores spaces and colons there (Song.pm:1519).
      for (final (source, column) in [('{:c: [C]}', 6), ('{ : c: [C]}', 8)]) {
        final line = _comment(source);
        expect(line.comment, equals('[C]'));
        expect(line.tokens.single.span.column, equals(column));
      }
    });

    test('has the columns of a value around a space and a colon', () {
      for (final (source, comment, column) in [
        ('{c : [C]}', '[C]', 6),
        ('{c: :}', ':', 5),
        ('{c : :}', ':', 6),
        ('{c: :) a}', ':) a', 5),
      ]) {
        final line = _comment(source);
        expect(line.comment, equals(comment), reason: source);
        expect(line.tokens.single.span.column, column, reason: source);
      }
    });

    test('is one text when there is no chord', () {
      final tokens = _comment('{highlight: Slowly}').tokens;
      expect((tokens.single as TextToken).text, equals('Slowly'));
    });

    test('keeps a backslash that escapes nothing', () {
      final line = _comment(r'{comment: AC\DC [C] \[x\]}');
      expect(
        line.tokens.whereType<TextToken>().map((token) => token.text),
        equals([r'AC\DC ', ' [x]']),
      );
    });

    test('has no directives and keeps a substitution as text', () {
      final line = _comment(r'{comment: see {c: b\} [C]}');
      expect(line.tokens.whereType<InlineDirectiveToken>(), isEmpty);
      expect(line.tokens.whereType<ChordToken>().single.raw, equals('C'));
    });

    test('reads the lower case roots of notes mode', () {
      final song = ChordPro.parseSong('{c: [c]}', notesMode: true);
      final token = song.sections.single.lines.single.tokens.single;
      expect((token as ChordToken).chord?.root, equals('c'));
    });
  });

  group('Song.transposed', () {
    test('moves the chords of every kind of comment', () {
      const names = [
        'comment', 'c', 'comment_italic', 'ci', 'comment_box', 'cb', //
        'highlight',
      ];
      expect(
        {for (final name in names) _moved('{$name: Intro [C] [(G)]}', 2)},
        equals({'Intro [D] [(A)]'}),
      );
    });

    test('moves the text and the tokens of a comment together', () {
      const source = r'{c: \[C] [] [C] [Chorus] [*C] [^] [C/E] [] end}';
      final song = ChordPro.parseSong('{key: C}\n$source').transposed(1);
      final line = song.sections.single.lines.single;
      expect(
        line.comment,
        equals(r'\[C] [] [Db] [Chorus] [*C] [^] [Db/F] [] end'),
      );
      expect(
        line.tokens.whereType<ChordToken>().map((token) => token.raw),
        equals(['Db', 'Chorus', 'Db/F']),
      );
    });

    test('leaves a comment that has no tokens', () {
      const span = SourceSpan(line: 1, column: 1, length: 1);
      const line = Line.comment(
        comment: 'Play [C]',
        commentStyle: CommentStyle.plain,
        span: span,
      );
      const song = Song(
        metadata: Metadata(),
        sections: [
          Section(kind: SectionKind.loose, lines: [line], span: span),
        ],
      );
      expect(song.transposed(2), equals(song));
    });
  });
}
