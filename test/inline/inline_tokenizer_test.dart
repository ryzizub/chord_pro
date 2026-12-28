import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

RawLine _line(String text) => RawLine(number: 1, text: text);

void main() {
  group('tokenizeInline recovery', () {
    test('an unterminated `{` stays literal text', () {
      final tokens = tokenizeInline(
        const RawLine(number: 1, text: 'a {not a directive'),
      );
      expect(
        tokens.whereType<TextToken>().map((t) => t.text).join(),
        'a {not a directive',
      );
      expect(tokens.whereType<InlineDirectiveToken>(), isEmpty);
    });

    test('an unterminated `[` stays literal text', () {
      final tokens = tokenizeInline(
        const RawLine(number: 1, text: 'a [C unfinished'),
      );
      expect(
        tokens.whereType<TextToken>().map((t) => t.text).join(),
        'a [C unfinished',
      );
      expect(tokens.whereType<ChordToken>(), isEmpty);
    });

    test('the token list is unmodifiable', () {
      final tokens = tokenizeInline(const RawLine(number: 1, text: '[C]hi'));
      expect(tokens.clear, throwsUnsupportedError);
    });
  });

  group('tokenizeInline', () {
    test('plain text → single TextToken', () {
      final tokens = tokenizeInline(_line('Mama, take this badge'));
      expect(tokens, hasLength(1));
      expect(tokens.single, isA<TextToken>());
      expect((tokens.single as TextToken).text, 'Mama, take this badge');
    });

    test('inline chord splits text', () {
      final tokens = tokenizeInline(_line('[G]Mama, take this [D]badge'));
      expect(tokens.map((t) => t.runtimeType.toString()).toList(), [
        'ChordToken',
        'TextToken',
        'ChordToken',
        'TextToken',
      ]);
      final first = tokens[0] as ChordToken;
      expect(first.raw, 'G');
      expect(first.chord?.root, 'G');
      expect((tokens[1] as TextToken).text, 'Mama, take this ');
      expect((tokens[3] as TextToken).text, 'badge');
    });

    test('annotation token', () {
      final tokens = tokenizeInline(_line('[*capo on 3]'));
      expect(tokens, hasLength(1));
      expect(tokens.single, isA<AnnotationToken>());
      expect((tokens.single as AnnotationToken).text, 'capo on 3');
    });

    test('inline directive token', () {
      final tokens = tokenizeInline(_line('before {comment: hey} after'));
      expect(tokens, hasLength(3));
      expect(tokens[1], isA<InlineDirectiveToken>());
      final directive = (tokens[1] as InlineDirectiveToken).directive;
      expect(directive.name, 'comment');
      expect(directive.value, 'hey');
    });

    test('unterminated bracket is treated as literal', () {
      final tokens = tokenizeInline(_line('unclosed [G'));
      expect(tokens.every((t) => t is TextToken), isTrue);
      final joined = tokens.cast<TextToken>().map((t) => t.text).join();
      expect(joined, 'unclosed [G');
    });

    test('backslash escapes brackets and braces', () {
      final tokens = tokenizeInline(_line(r'literal \[G\] and \{x\}'));
      expect(tokens, hasLength(1));
      expect((tokens.single as TextToken).text, 'literal [G] and {x}');
    });

    test('keeps a backslash before any other character', () {
      // The format has only `\` at the end of a line and before `u`.
      const source = r'AC\DC \_o_/ C:\new \"so\" \%{x} \| end\';
      final tokens = tokenizeInline(_line(source));
      expect((tokens.single as TextToken).text, equals(source));
    });

    test('reads the markup after a backslash that escapes nothing', () {
      final tokens = tokenizeInline(_line(r'a\b[C]c\\[G]d\ [D]'));
      expect(
        [
          for (final token in tokens)
            switch (token) {
              TextToken(:final text) => text,
              ChordToken(:final raw) => '<$raw>',
              _ => '?',
            },
        ],
        equals([r'a\b', '<C>', r'c\', '<G>', r'd\ ', '<D>']),
      );
      expect(
        tokens.map((token) => token.span.column),
        equals([1, 4, 7, 10, 13, 16]),
      );
    });

    test('unparseable chord keeps raw, chord is null', () {
      final tokens = tokenizeInline(_line('[???]'));
      final chord = tokens.single as ChordToken;
      expect(chord.raw, '???');
      expect(chord.chord, isNull);
    });

    test('keeps a metadata substitution as text', () {
      // chordpro-configuration-format-strings: `%{title}` in a text stands
      // for the metadata item.
      final tokens = tokenizeInline(
        _line('By %{artist} and %{album|on %{}|{c}} [C]100%{c: x}'),
      );
      expect(
        tokens.whereType<TextToken>().map((token) => token.text),
        equals(['By %{artist} and %{album|on %{}|{c}} ', '100%{c: x}']),
      );
      expect(tokens.whereType<InlineDirectiveToken>(), isEmpty);
    });

    test('reads a directive after an open substitution as before', () {
      final tokens = tokenizeInline(_line('5 %{x {c: a}'));
      expect(tokens.whereType<InlineDirectiveToken>(), hasLength(1));
    });

    test('[^] emits ChordRecallToken, not ChordToken', () {
      final tokens = tokenizeInline(_line('[^]word'));
      expect(tokens, hasLength(2));
      expect(tokens[0], isA<ChordRecallToken>());
      expect(tokens[1], isA<TextToken>());
    });

    test('multiple [^] tokens', () {
      final tokens = tokenizeInline(_line('[^][^]'));
      expect(tokens, hasLength(2));
      expect(tokens.every((t) => t is ChordRecallToken), isTrue);
    });
  });
}
