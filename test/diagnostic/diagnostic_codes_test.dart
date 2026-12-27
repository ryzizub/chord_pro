import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

List<DiagnosticCode> _codes(String source, {bool strict = false}) =>
    ChordPro.parse(source, strict: strict)
        .diagnostics
        .map((d) => d.code)
        .toList();

void main() {
  group('diagnostics carry a code for every condition the parser reports', () {
    test('unterminated section', () {
      expect(
        _codes('{start_of_chorus}\n[C]hi\n'),
        [DiagnosticCode.unterminatedSection],
      );
    });

    test('nested section is auto-closed', () {
      expect(
        _codes('{start_of_verse}\na\n{start_of_chorus}\nb\n{end_of_chorus}'),
        [DiagnosticCode.nestedSection],
      );
    });

    test('stray end directive', () {
      expect(_codes('[C]hi\n{end_of_chorus}'), [DiagnosticCode.strayEnd]);
    });

    test('mismatched end directive', () {
      expect(
        _codes('{start_of_verse}\na\n{end_of_chorus}'),
        [DiagnosticCode.mismatchedEnd],
      );
    });

    test('empty and malformed {image}', () {
      expect(_codes('{image}'), [DiagnosticCode.emptyImage]);
      expect(_codes('{image:}'), [DiagnosticCode.emptyImage]);
      // `{image: ""}` names nothing, so it is malformed rather than an
      // image with no source.
      expect(_codes('{image: ""}'), [DiagnosticCode.malformedImage]);
    });

    test('malformed {define} / {chord}', () {
      expect(
        _codes('{define: ""}'),
        [DiagnosticCode.malformedChordDefinition],
      );
      expect(
        _codes('{chord: []}'),
        [DiagnosticCode.malformedChordDefinition],
      );
      // A body that names a chord is fine, however sparse.
      expect(_codes('{define: G}'), isEmpty);
    });

    test('empty {meta}', () {
      expect(_codes('{meta}'), [DiagnosticCode.emptyMeta]);
      expect(_codes('{meta:}'), [DiagnosticCode.emptyMeta]);
    });

    test('a numeric metadata directive given a non-number', () {
      final result = ChordPro.parse('{capo: high}\n{year: MCMXCIX}\n'
          '{tempo: fast}\n{columns: many}\n{transpose: up}');
      expect(
        result.diagnostics.map((d) => d.code),
        everyElement(DiagnosticCode.invalidNumericValue),
      );
      expect(result.diagnostics, hasLength(5));
      // The message names the directive and the offending value.
      expect(result.diagnostics.first.message, contains('capo'));
      expect(result.diagnostics.first.message, contains('high'));
      // The span points at the directive, not at line 1 by default.
      expect(result.diagnostics[1].span.line, 2);
      // And the value is still dropped rather than guessed at.
      expect(result.songs.first.metadata.capo, isNull);
    });

    test('a name in a grid that is no chord', () {
      // The reference implementation reports the same names.
      final result = ChordPro.parse(
        '{sog}\n'
        '[Bar] [C] | C . Foo~G [Foo] | (Baz) *Solo G~*x . | [*Coda] [Fin]\n'
        '| N.C. . / %{key} | % . %% . |\n'
        '|s dn . up x |\n'
        '{eog}\n[Foo]la',
      );
      expect(
        result.diagnostics.map((d) => d.code),
        everyElement(DiagnosticCode.unknownChord),
      );
      expect(
        [
          for (final d in result.diagnostics)
            (d.span.column, d.span.length, d.message),
        ],
        equals([
          (1, 5, 'Unknown chord "Bar". Write [*Bar] for a text.'),
          (17, 5, 'Unknown chord "Foo". Write *Foo for a text.'),
          (31, 5, 'Unknown chord "(Baz)". Write *(Baz) for a text.'),
          (60, 5, 'Unknown chord "Fin". Write [*Fin] for a text.'),
        ]),
      );
    });

    test('a bracket that is no chord, once for each text and song', () {
      final result = ChordPro.parse('''
[Chorus]la [C stop]la [Chorus]la
{comment: [Chorus] [Foo]}
[D<sup>aug</sup>]la
{new_song}
[Chorus]la
''');
      expect(
        result.diagnostics.map((d) => d.code),
        everyElement(DiagnosticCode.unknownChord),
      );
      expect(
        result.diagnostics.map((d) => d.span),
        equals(const [
          SourceSpan(line: 1, column: 1, length: 8),
          SourceSpan(line: 1, column: 12, length: 8),
          SourceSpan(line: 2, column: 20, length: 5),
          SourceSpan(line: 3, column: 1, length: 17),
          SourceSpan(line: 5, column: 1, length: 8),
        ]),
      );
      expect(result.diagnostics.first.message, contains('"Chorus"'));
    });

    test('no bracket that the format or this parser defines', () {
      const source = '[C]a [(C)]b [G C]c [*Chorus]d [ ]e [|]f []g [^]h [NC]i '
          '[n.c.]j [N.C.]k [4m]l [IV]m [/B]n [<b>C</b>]o [%{key}]p [G x2]q '
          r'\[Chorus]';
      expect(_codes(source), isEmpty);
    });

    test('no bracket in a tab or in a section for another selector', () {
      expect(_codes('{sot}\n[Chorus]\n{eot}'), isEmpty);
      expect(_codes('{sov-guitar}\n[Chorus]\n{eov-guitar}'), isEmpty);
      expect(_codes('{comment-guitar: [Chorus]}'), isEmpty);
    });

    test('a {key} that names no key', () {
      // Song.pm:2261 reports these and ignores the directive.
      for (final key in ['am', 'es', '1', 'IV', 'Chorus', 'C/x']) {
        expect(_codes('{key: $key}'), [DiagnosticCode.invalidKey], reason: key);
        expect(_codes('{meta: key $key}'), [DiagnosticCode.invalidKey]);
      }
      final diagnostic =
          ChordPro.parse('{title: x}\n{key: am}').diagnostics.single;
      expect(diagnostic.message, contains('"am"'));
      expect(diagnostic.span.line, 2);
    });

    test('a {key} that can be read', () {
      const keys = ['C', 'F#m', '[G]', 'Bes', 'Es-Dur', 'D dorian', 'C/Am', ''];
      for (final key in keys) {
        expect(_codes('{key: $key}'), isEmpty, reason: key);
      }
      // A key for another selector is not in this song.
      expect(_codes('{key-guitar: x}'), isEmpty);
    });

    test('a chorus recall inside an open section', () {
      expect(
        _codes('{start_of_verse}\n[C]a\n{chorus}\n[G]b\n{end_of_verse}'),
        [DiagnosticCode.chorusRecallInsideSection],
      );
    });

    group('settings.strict', () {
      test('warns when the song declares no key', () {
        expect(_codes('{title: x}', strict: true), [DiagnosticCode.missingKey]);
      });

      test('a {meta: key …} declaration satisfies it', () {
        // The check reads the reduced metadata, so the `{meta}` form
        // counts exactly as `{key}` does.
        expect(_codes('{meta: key D}', strict: true), isEmpty);
        expect(_codes('{key: D}', strict: true), isEmpty);
      });

      test('the span points at the song that is missing the key', () {
        final result = ChordPro.parse(
          '{title: A}\n{key: C}\n{new_song}\n{title: B}\n',
          strict: true,
        );
        expect(result.diagnostics, hasLength(1));
        expect(result.diagnostics.single.code, DiagnosticCode.missingKey);
        // Line 4 is `{title: B}`, the second song's first directive —
        // not line 1, which belongs to the song that has a key.
        expect(result.diagnostics.single.span.line, 4);
      });
    });

    test('a clean song produces no diagnostics', () {
      expect(
        _codes('{title: x}\n{start_of_verse}\n[C]hi\n{end_of_verse}'),
        isEmpty,
      );
    });
  });
}
