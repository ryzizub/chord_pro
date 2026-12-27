import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

void main() {
  group('FormattingProps', () {
    test('isEmpty is true only when nothing is set', () {
      expect(const FormattingProps().isEmpty, isTrue);
      expect(const FormattingProps(font: 'Times').isEmpty, isFalse);
      expect(const FormattingProps(size: '12').isEmpty, isFalse);
      expect(const FormattingProps(colour: 'red').isEmpty, isFalse);
    });

    test('forTarget returns an empty record for an unset target', () {
      const settings = FormattingSettings();
      expect(settings.forTarget('chord').isEmpty, isTrue);
      expect(settings.isEmpty, isTrue);
    });
  });

  group('FormattingSettings', () {
    test('collects font/size/colour overrides per target', () {
      const source = '''
{chordfont: Times}
{chordsize: 12}
{chordcolour: blue}
{textfont: Helvetica}
{titlecolour: red}
''';
      final song = ChordPro.parseSong(source);
      final chord = song.formatting.forTarget('chord');
      expect(chord.font, 'Times');
      expect(chord.size, '12');
      expect(chord.colour, 'blue');
      final text = song.formatting.forTarget('text');
      expect(text.font, 'Helvetica');
      final title = song.formatting.forTarget('title');
      expect(title.colour, 'red');
    });

    test('accepts short forms (cf/cs/tf/ts)', () {
      const source = '{cf: Mono}\n{cs: 14}\n{tf: Serif}\n{ts: 11}';
      final song = ChordPro.parseSong(source);
      expect(song.formatting.forTarget('chord').font, 'Mono');
      expect(song.formatting.forTarget('chord').size, '14');
      expect(song.formatting.forTarget('text').font, 'Serif');
      expect(song.formatting.forTarget('text').size, '11');
    });

    test('accepts both colour and color spellings', () {
      const source = '{chordcolor: green}';
      final song = ChordPro.parseSong(source);
      expect(song.formatting.forTarget('chord').colour, 'green');
    });

    group('an empty value', () {
      FormattingProps text(String source) =>
          ChordPro.parseSong(source).formatting.forTarget('text');

      test('goes back one step for each directive', () {
        const source = '{textcolour: red}\n{textcolour: green}';
        expect(text(source).colour, 'green');
        expect(text('$source\n{textcolour}').colour, 'red');
        expect(text('$source\n{textcolor:}').colour, 'red');
        expect(text('$source\n{textcolour}\n{textcolour}').colour, isNull);
        expect(text('{textcolour}\n$source').colour, 'green');
      });

      test('leaves no trace when the default applies again', () {
        final song = ChordPro.parseSong('{chordsize: 12}\n{chordsize}');
        expect(song.formatting.isEmpty, isTrue);
      });

      test('changes only its own property', () {
        final props = text('{textfont: a}\n{textsize: 9}\n{textfont}');
        expect(props, const FormattingProps(size: '9'));
      });
    });

    group('a font with a size', () {
      FormattingProps chord(String source) =>
          ChordPro.parseSong(source).formatting.forTarget('chord');

      test('sets both', () {
        expect(
          chord('{chordfont: arial bold 10.5}'),
          const FormattingProps(font: 'arial bold', size: '10.5'),
        );
        expect(chord('{chordfont: Font2}').font, 'Font2');
        expect(chord('{chordfont: Font2}').size, isNull);
      });

      test('is reset as a whole', () {
        expect(chord('{chordfont: sans 13}\n{chordfont}').isEmpty, isTrue);
        expect(
          chord('{chordsize: 9}\n{chordfont: sans 13}\n{chordfont}').size,
          '9',
        );
      });
    });

    group('the chorus', () {
      FormattingProps chorus(String source) =>
          ChordPro.parseSong(source).formatting.forTarget('chorus');

      test('follows the text', () {
        expect(
          chorus('{textfont: sans 13}\n{textcolour: blue}'),
          const FormattingProps(font: 'sans', size: '13', colour: 'blue'),
        );
        expect(
          chorus('{choruscolour: red}\n{textcolour: blue}').colour,
          'blue',
        );
        expect(
          chorus('{textcolour: blue}\n{choruscolour: red}').colour,
          'red',
        );
        expect(
          chorus('{choruscolour: red}\n{textcolour: blue}\n{textcolour}')
              .colour,
          'red',
        );
      });

      test('does not change the text', () {
        final song = ChordPro.parseSong('{choruscolour: red}');
        expect(song.formatting.forTarget('text').isEmpty, isTrue);
      });
    });

    test('isEmpty when no formatting directives are declared', () {
      final song = ChordPro.parseSong('{title: Plain}');
      expect(song.formatting.isEmpty, isTrue);
    });
  });
}
