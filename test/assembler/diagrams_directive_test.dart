import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

void main() {
  group('{diagrams} and its legacy names', () {
    DiagramsSetting? parse(String source) =>
        ChordPro.parseSong(source).diagrams;

    test('{grid} turns the diagrams on again after {no_grid}', () {
      expect(parse('{no_grid}')?.enabled, isFalse);
      expect(parse('{no_grid}\n{grid}')?.enabled, isTrue);
      expect(parse('{ng}\n{g}')?.enabled, isTrue);
    });

    test('{grid} takes the values of {diagrams}', () {
      expect(parse('{grid: off}')?.enabled, isFalse);
      expect(parse('{grid: right}')?.position, DiagramsPosition.right);
    });

    test('every value that means false turns the diagrams off', () {
      for (final value in ['0', 'off', 'false', 'null', 'no', 'none']) {
        expect(parse('{diagrams: $value}')?.enabled, isFalse, reason: value);
      }
    });

    test('the position stays until another one is given', () {
      const top = '{diagrams: top}\n';
      expect(
        parse('$top{diagrams: off}'),
        const DiagramsSetting(enabled: false, position: DiagramsPosition.top),
      );
      expect(
        parse('$top{no_grid}\n{grid}'),
        const DiagramsSetting(enabled: true, position: DiagramsPosition.top),
      );
      expect(
        parse('$top{diagrams: below}')?.position,
        DiagramsPosition.below,
      );
    });
  });
}
