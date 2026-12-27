import 'package:chord_pro/src/directive/kv_parser.dart';
import 'package:test/test.dart';

void main() {
  group('parseKv', () {
    test('plain key=value pairs', () {
      expect(parseKv('a=1 b=2'), {'a': '1', 'b': '2'});
    });

    test('quoted value preserves whitespace', () {
      expect(parseKv('label="My Label" id=x'), {
        'label': 'My Label',
        'id': 'x',
      });
    });

    test('single-quoted value with escape', () {
      expect(parseKv(r"label='it\'s nice'"), {'label': "it's nice"});
    });

    test(r'`\n` in a quoted value is a new line', () {
      expect(parseKv(r'label="Verse 1\nAll"'), {'label': 'Verse 1\nAll'});
      expect(parseKv(r'label="a\\n\"b\""'), {'label': r'a\n"b"'});
    });

    test('a bare attribute is on', () {
      expect(parseKv('persist label="X"'), {'persist': '1', 'label': 'X'});
      expect(parseKv('omit'), {'omit': '1'});
    });

    test('a bare attribute with `no` before it is off', () {
      for (final word in ['nocenter', 'no-center', 'no_center', 'NoCenter']) {
        expect(parseKv(word), {'center': '0'}, reason: word);
      }
      expect(parseKv('no'), {'no': '1'});
      expect(parseKv('nocenter=1'), {'nocenter': '1'});
    });

    test('lowercases keys', () {
      expect(parseKv('Foo=bar BAZ=qux'), {'foo': 'bar', 'baz': 'qux'});
    });
  });

  group('parseKv recovery', () {
    test('an unterminated quoted value runs to the end of the input', () {
      expect(parseKv('label="Verse 1'), {'label': 'Verse 1'});
      expect(parseKv("label='Verse 1"), {'label': 'Verse 1'});
    });

    test('a trailing equals gives an empty value', () {
      expect(parseKv('label='), {'label': ''});
    });
  });

  group('parseKv with defaultKey', () {
    test('bare leading value goes to defaultKey', () {
      expect(parseKv('Verse 1', defaultKey: 'label'), {'label': 'Verse 1'});
    });

    test('a value that does not start with key=value is taken whole', () {
      for (final value in [
        'Verse 1 of x=2',
        'Verse 1 label="V"',
        'x = 2',
        '"Big" bad wolf',
        '"Verse 1" align="left"',
      ]) {
        expect(parseKv(value, defaultKey: 'label'), {'label': value});
      }
    });

    test('a value that starts with key=value has attributes only', () {
      expect(
        parseKv('cc=x label="Final"', defaultKey: 'label'),
        {'cc': 'x', 'label': 'Final'},
      );
    });

    test('explicit label= takes precedence over bare default', () {
      // Spec: explicit `label="X"` wins; the bare prefix is not present.
      expect(
        parseKv('label="Final"', defaultKey: 'label'),
        {'label': 'Final'},
      );
    });

    test('quotes around the whole value are left out', () {
      expect(
        parseKv('"Final Chorus"', defaultKey: 'label'),
        {'label': 'Final Chorus'},
      );
    });

    test('shape default key for grid 4x4 form', () {
      expect(parseKv('4x4', defaultKey: 'shape'), {'shape': '4x4'});
    });
  });
}
