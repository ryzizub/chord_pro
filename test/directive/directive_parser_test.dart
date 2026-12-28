import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

RawLine _line(String text) => RawLine(number: 1, text: text);

void main() {
  group('parseDirectiveLine', () {
    test('parses bare directive', () {
      final d = parseDirectiveLine(_line('{new_song}'))!;
      expect(d.name, 'new_song');
      expect(d.value, isNull);
      expect(d.selector, isNull);
      expect(d.polarity, Polarity.none);
    });

    test('parses directive with colon value', () {
      final d = parseDirectiveLine(_line('{title: Hello World}'))!;
      expect(d.name, 'title');
      expect(d.value, 'Hello World');
    });

    test('parses directive with whitespace-separated value', () {
      final d = parseDirectiveLine(_line('{meta artist Bob Dylan}'))!;
      expect(d.name, 'meta');
      expect(d.value, 'artist Bob Dylan');
    });

    test('reads a space before the colon as part of the separator', () {
      // chordpro-cheat_sheet: "Arguments to directives may be separated by a
      // colon : and/or whitespace."
      for (final source in [
        '{key : G}',
        '{key :G}',
        '{key  :  G}',
        '{key\t:\tG}',
      ]) {
        final d = parseDirectiveLine(_line(source))!;
        expect((d.name, d.value), equals(('key', 'G')), reason: source);
      }
    });

    test('reads a space before the colon after a selector', () {
      final d = parseDirectiveLine(_line('{key-guitar! : G}'))!;
      expect(d.name, equals('key'));
      expect(d.selector, equals('guitar'));
      expect(d.polarity, equals(Polarity.negative));
      expect(d.value, equals('G'));
    });

    test('keeps a colon that starts the value', () {
      for (final (source, value) in [
        ('{c: :) smile}', ':) smile'),
        ('{c : :) smile}', ':) smile'),
        ('{c::) smile}', ':) smile'),
        ('{c: : x}', ': x'),
        ('{c: :}', ':'),
        ('{c a : b}', 'a : b'),
        ('{c : a : b}', 'a : b'),
      ]) {
        final d = parseDirectiveLine(_line(source))!;
        expect((d.name, d.value), equals(('c', value)), reason: source);
      }
    });

    test('has an empty value after a separator alone', () {
      for (final source in ['{soc:}', '{soc }', '{soc :}', '{soc : }']) {
        expect(parseDirectiveLine(_line(source))!.value, '', reason: source);
      }
    });

    test('lowercases name', () {
      final d = parseDirectiveLine(_line('{Title: X}'))!;
      expect(d.name, 'title');
    });

    test('captures positive selector', () {
      final d = parseDirectiveLine(_line('{title-guitar: Fancy}'))!;
      expect(d.name, 'title');
      expect(d.selector, 'guitar');
      expect(d.polarity, Polarity.positive);
      expect(d.value, 'Fancy');
    });

    test('captures negative selector via legacy + form', () {
      final d = parseDirectiveLine(_line('{title+pdf: Plain}'))!;
      expect(d.selector, 'pdf');
      expect(d.polarity, Polarity.negative);
    });

    test('captures spec-form postfix ! negation', () {
      final d = parseDirectiveLine(_line('{title-guitar!: Plain}'))!;
      expect(d.selector, 'guitar');
      expect(d.polarity, Polarity.negative);
    });

    test('still accepts non-spec prefix !sel for backward compatibility', () {
      final d = parseDirectiveLine(_line('{title-!guitar: Plain}'))!;
      expect(d.selector, 'guitar');
      expect(d.polarity, Polarity.negative);
    });

    test('returns null for malformed line (no closing brace)', () {
      expect(parseDirectiveLine(_line('{title: oops')), isNull);
    });

    test('returns null when line has trailing content', () {
      expect(parseDirectiveLine(_line('{title: X} and more')), isNull);
    });

    test('returns null for empty name', () {
      expect(parseDirectiveLine(_line('{}')), isNull);
      expect(parseDirectiveLine(_line('{ : }')), isNull);
    });

    test('runs to the last `}` of the line', () {
      expect(parseDirectiveLine(_line('{c: a } b}'))!.value, 'a } b');
      expect(
        parseDirectiveLine(_line('{subtitle: of %{title}}'))!.value,
        'of %{title}',
      );
    });

    test('reads two directives on one line as one', () {
      final d = parseDirectiveLine(_line('{c: a}{c: b}'))!;
      expect(d.name, 'c');
      expect(d.value, 'a}{c: b');
      expect(d.span, const SourceSpan(line: 1, column: 1, length: 12));
    });

    test('closes on a last `}` that follows a backslash', () {
      expect(parseDirectiveLine(_line(r'{c: x \}'))!.value, r'x \');
    });

    test('ignores spaces and colons before the name', () {
      final spaced = parseDirectiveLine(_line('{ c: x }'))!;
      expect(spaced.name, 'c');
      expect(spaced.value, 'x');
      final colon = parseDirectiveLine(_line('{:c: x}'))!;
      expect(colon.name, 'c');
      expect(colon.value, 'x');
    });

    test('tolerates surrounding whitespace', () {
      final d = parseDirectiveLine(_line('   {capo: 3}   '))!;
      expect(d.name, 'capo');
      expect(d.value, '3');
    });

    test('records span covering the braces', () {
      final d = parseDirectiveLine(_line('  {key: G}'))!;
      expect(d.span.line, 1);
      expect(d.span.column, 3);
      expect(d.span.length, '{key: G}'.length);
    });
  });
}
