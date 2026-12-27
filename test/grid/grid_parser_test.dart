import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

GridLine parse(String text, {bool notesMode = false}) =>
    parseGridLine(RawLine(number: 1, text: text), notesMode: notesMode);

/// [part] in a short form: the chord, `?text` for a name that is no chord,
/// or the symbol.
String describePart(GridCellPart part) => switch (part) {
      GridChord(chord: null, :final text) => '?$text',
      GridChord(:final text) => text,
      GridEmpty() => '.',
      GridSlash() => '/',
      GridStrumMark(:final text) => '!$text',
    };

/// [token] in a short form: `<kind volta >` for a bar line, the parts of a
/// cell with a `~` between them, or `%`.
String describe(GridToken token) => switch (token) {
      GridBar(:final kind, :final volta, :final alignsVolta) =>
        '<${kind.name}${volta ?? ''}${alignsVolta ? '>' : ''}>',
      GridRepeat(:final measures) => '%' * measures,
      GridCell(:final parts) => parts.map(describePart).join('~'),
    };

String tokens(String text, {bool notesMode = false}) =>
    parse(text, notesMode: notesMode).tokens.map(describe).join(' ');

/// The chords in each cell of [line] that is not empty, by its text.
Map<String, String> chordsByText(String line) => {
      for (final cell in parse(line).tokens.whereType<GridCell>())
        for (final part in cell.parts.whereType<GridChord>())
          part.text: part.chords.join(' '),
    };

String margin(List<InlineToken> tokens) => tokens
    .map(
      (t) => switch (t) {
        TextToken(:final text) => text,
        ChordToken(:final raw) => '[$raw]',
        _ => '?',
      },
    )
    .join();

/// The bar symbols of the page.
const Map<String, GridBarKind> barKinds = {
  '|': GridBarKind.single,
  '||': GridBarKind.doubled,
  '|.': GridBarKind.end,
  '|:': GridBarKind.repeatStart,
  ':|': GridBarKind.repeatEnd,
  ':|:': GridBarKind.repeatEndStart,
};

void main() {
  // https://www.chordpro.org/chordpro/directives-env_grid/
  group('bar lines', () {
    test('every symbol of the page', () {
      barKinds.forEach((symbol, kind) {
        final bar = parse('$symbol C |').tokens.first as GridBar;
        expect(bar.kind, kind, reason: symbol);
        expect(bar.text, symbol);
        expect(bar.volta, isNull, reason: symbol);
        expect(bar.alignsVolta, isFalse, reason: symbol);
      });
    });

    test('voltas', () {
      expect(
        tokens('|1 A . :|2 B . :|2> C . |10 D . |'),
        '<single1> A . <repeatEnd2> B . <repeatEnd2>> C . <single10> D . '
        '<single>',
      );
    });

    test('the Chordii forms', () {
      expect(
        tokens('| } C { D }{ |'),
        '<single> <repeatEnd> C <repeatStart> D <repeatEndStart> <single>',
      );
    });

    test('a word that only looks like a bar line keeps its text', () {
      expect(tokens('| C ||: |1,2 |'), '<single> C ?||: ?|1,2 <single>');
      expect(
        tokens('|99999999999999999999 C |'),
        '?|99999999999999999999 C <single>',
      );
    });
  });

  group('cells', () {
    test('chords, empty cells and slashes', () {
      expect(tokens('| C . / | C/G |'), '<single> C . / <single> C/G <single>');
    });

    test('several chords in one cell', () {
      expect(
        tokens('| C7~F ~A G~ C~.~G C~/ |'),
        '<single> C7~F .~A G~. C~.~G C~/ <single>',
      );
    });

    test('a chord has its name and value', () {
      final cell = parse('| [Am7] |').tokens[1] as GridCell;
      final chord = cell.parts.single as GridChord;
      expect(chord.text, 'Am7');
      expect(chord.chord, Chord.tryParse('Am7'));
    });

    test('a chord with something around it keeps its text', () {
      // Each of them moves with the song, see song_grid_transpose_test.dart.
      expect(chordsByText('| (C) [(D)] <b>E</b> F,G |A . |1,2 *B |'), {
        '(C)': 'C',
        '(D)': 'D',
        '<b>E</b>': 'E',
        'F,G': 'F G',
        '|A': 'A',
        '|1,2': '',
        'B': '',
      });
      final several = parse('| F,G |').tokens[1] as GridCell;
      expect((several.parts.single as GridChord).chord, isNull);
    });

    test('a name that is no chord keeps its text', () {
      expect(
        tokens('| xyz *Solo * ./. %. |'),
        '<single> ?xyz ?Solo ?* ?./. ?%. <single>',
      );
    });

    test('markup with a space is one word', () {
      expect(
        tokens('| <span color="red">x</span> . |'),
        '<single> ?<span color="red">x</span> . <single>',
      );
    });

    test('lower case names are chords in notes mode', () {
      expect(tokens('| d |'), '<single> ?d <single>');
      expect(tokens('| d |', notesMode: true), '<single> d <single>');
    });

    test('repeats', () {
      expect(tokens('| % . | %% . |'), '<single> % . <single> %% . <single>');
    });
  });

  group('margins', () {
    test('stand before the first and after the last bar line', () {
      final line = parse('Coda  || G7 . |. last [Am]time ');
      expect(margin(line.leftMargin), 'Coda');
      expect(line.tokens.map(describe).join(' '), '<doubled> G7 . <end>');
      expect(margin(line.rightMargin), 'last [Am]time');
      expect((line.rightMargin[1] as ChordToken).chord, Chord.tryParse('Am'));
    });

    test('keep their place when the line is indented', () {
      for (final indent in ['', ' ', '  ', '   ', '\t']) {
        final line = parse('${indent}Coda [G] | C |');
        expect(margin(line.leftMargin), 'Coda [G]', reason: '"$indent"');
        expect(
          line.leftMargin.map((t) => t.span.column),
          [indent.length + 1, indent.length + 6],
          reason: '"$indent"',
        );
      }
      expect(margin(parse(' [G]x | C |').leftMargin), '[G]x');
      expect(margin(parse(' Coda').leftMargin), 'Coda');
      expect(margin(parse('| x').rightMargin), 'x');
    });

    test('are empty when nothing stands there', () {
      final line = parse('  | C |  ');
      expect(line.leftMargin, isEmpty);
      expect(line.rightMargin, isEmpty);
    });

    test('a line without a bar line is all left margin', () {
      final line = parse('Coda [G]text');
      expect(margin(line.leftMargin), 'Coda [G]text');
      expect(line.tokens, isEmpty);
      expect(line.rightMargin, isEmpty);
    });

    test('a first bar line `:|` is no margin text', () {
      // The reference implementation puts the `:` into the margin, see
      // doc/reference/non-spec-extensions.md.
      final line = parse('A :| C . |');
      expect(margin(line.leftMargin), 'A');
      expect(line.tokens.map(describe).join(' '), '<repeatEnd> C . <single>');
      expect(tokens(':| C |'), '<repeatEnd> C <single>');
      expect(margin(parse('Coda:| C |').leftMargin), 'Coda:');
    });

    test('text after the last bar line is margin text without a bar', () {
      final line = parse('| C . | D .');
      expect(line.tokens.map(describe).join(' '), '<single> C . <single>');
      expect(margin(line.rightMargin), 'D .');
    });

    test('a blank line has nothing', () {
      expect(parse('  ').isEmpty, isTrue);
      expect(parse('| C |').isEmpty, isFalse);
      expect(parse('Coda').isEmpty, isFalse);
    });
  });

  group('strum lines', () {
    test('`S` draws the bar lines and `s` leaves them out', () {
      expect(parse('|S u d |').strum, GridStrum.withBars);
      expect(parse('|s u d |').strum, GridStrum.withoutBars);
      expect(parse('| u d |').strum, isNull);
      expect(
        parse('||S u |').tokens.first,
        isA<GridBar>().having((b) => b.kind, 'kind', GridBarKind.doubled),
      );
      expect(tokens('|:s u |'), '<repeatStart> !u <single>');
      expect(tokens('|1s u |'), '<single1> !u <single>');
      expect(parse('|S. u |').strum, isNull);
    });

    test('marks and chords', () {
      expect(
        tokens('|s dn~up d+ ~ux+ C | . x |'),
        '<single> !dn~!up !d+ .~!ux+ C <single> . !x <single>',
      );
      expect(tokens('| up |'), '<single> ?up <single>');
      expect(tokens('|S UP x+ |'), '<single> ?UP ?x+ <single>');
    });

    test('every mark of the page', () {
      const styles = {
        '': (arpeggio: false, muted: false, staccato: false),
        'a': (arpeggio: true, muted: false, staccato: false),
        'x': (arpeggio: false, muted: true, staccato: false),
        's': (arpeggio: false, muted: false, staccato: true),
      };
      for (final (name, direction) in [
        ('u', StrumDirection.up),
        ('d', StrumDirection.down),
      ]) {
        styles.forEach((suffix, style) {
          for (final accent in ['', '+']) {
            final text = '$name$suffix$accent';
            final cell = parse('|S $text |').tokens[1] as GridCell;
            final mark = cell.parts.single as GridStrumMark;
            expect(mark.text, text);
            expect(mark.direction, direction, reason: text);
            expect(mark.isAccented, accent == '+', reason: text);
            expect(mark.isArpeggio, style.arpeggio, reason: text);
            expect(mark.isMuted, style.muted, reason: text);
            expect(mark.isStaccato, style.staccato, reason: text);
          }
        });
      }
    });

    test('the long names, and `x` without a direction', () {
      GridStrumMark mark(String text) =>
          (parse('|S $text |').tokens[1] as GridCell).parts.single
              as GridStrumMark;
      expect(mark('up').direction, StrumDirection.up);
      expect(mark('dn').direction, StrumDirection.down);
      expect(mark('dn+').isAccented, isTrue);
      expect(mark('uxa+').isMuted, isTrue);
      expect(mark('uxa+').isArpeggio, isTrue);
      expect(mark('x').direction, isNull);
      expect(mark('x').isMuted, isTrue);
    });

    test('`d` is a chord in notes mode', () {
      // "If you are using notenames then you can not use `d` if that would
      // be a valid chord. Use `dn` instead."
      expect(
        tokens('|S d dn u |', notesMode: true),
        '<single> d !dn !u <single>',
      );
    });
  });

  group('values', () {
    test('every span covers its text in the source', () {
      const text = 'A [G]b  |s dn~C . | % |. x [Am]y';
      final line = parse(text);
      String at(SourceSpan s) =>
          text.substring(s.column - 1, s.column - 1 + s.length);

      expect(line.leftMargin.map((t) => at(t.span)), ['A ', '[G]', 'b']);
      expect(
        line.tokens.map((t) => at(t.span)),
        ['|s', 'dn~C', '.', '|', '%', '|.'],
      );
      expect(line.rightMargin.map((t) => at(t.span)), ['x ', '[Am]', 'y']);
    });

    test('are equal by content', () {
      const text = 'A |:1 C~. / u | %% |2> x';
      final a = parse('A |S C~. / u | %% :|2> x');
      final b = parse('A |S C~. / u | %% :|2> x');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.toString(), b.toString());
      expect(a, isNot(parse(text)));
      for (final other in [
        'B |S C~. / u | %% :|2> x',
        'A |s C~. / u | %% :|2> x',
        'A |S D~. / u | %% :|2> x',
        'A |S C~. / d | %% :|2> x',
        'A |S C~. / u | %  :|2> x',
        'A |S C~. / u | %% :|2  x',
        'A |S C~. / u | %% :|2> y',
      ]) {
        expect(a, isNot(parse(other)), reason: other);
      }
    });

    test('are unmodifiable', () {
      final line = parse('A | C | x');
      expect(line.leftMargin.clear, throwsUnsupportedError);
      expect(line.tokens.clear, throwsUnsupportedError);
      expect(line.rightMargin.clear, throwsUnsupportedError);
      expect(
        (line.tokens[1] as GridCell).parts.clear,
        throwsUnsupportedError,
      );
    });
  });
}
