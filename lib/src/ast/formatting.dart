import 'package:chord_pro/src/directive/directive.dart';
import 'package:chord_pro/src/util/equality.dart';

/// Per-target font/size/colour overrides parsed from `{chordfont}` and
/// friends.
class FormattingProps {
  /// Creates a new [FormattingProps].
  const FormattingProps({this.font, this.size, this.colour});

  /// Font family with its style and weight, e.g. `"arial bold"`. A size
  /// after it (`{chordfont: arial bold 14}`) is in [size].
  final String? font;

  /// Size; preserved as-is (e.g. `"12"`, `"120%"`, `"14pt"`).
  final String? size;

  /// Colour value; preserved as-is (e.g. `"red"`, `"#ff0000"`).
  final String? colour;

  /// Whether nothing has been set.
  bool get isEmpty => font == null && size == null && colour == null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FormattingProps &&
          other.font == font &&
          other.size == size &&
          other.colour == colour;

  @override
  int get hashCode => Object.hash(font, size, colour);
}

/// Document-wide formatting settings collected from font/size/colour
/// directives such as `{chordfont}`, `{textsize}`, `{titlecolour}`.
///
/// Such a directive changes what follows it, and one without a value goes
/// back to the previous value. The settings are those at the end of the
/// song; the directives with their positions are in `Song.directives`.
class FormattingSettings {
  /// Creates a new [FormattingSettings].
  const FormattingSettings({this.byTarget = const {}});

  /// All declared overrides keyed by target (e.g. `chord`, `text`,
  /// `title`, `chorus`, …).
  final Map<String, FormattingProps> byTarget;

  /// Returns the props for [target] or an empty record.
  FormattingProps forTarget(String target) =>
      byTarget[target] ?? const FormattingProps();

  /// Whether no settings have been declared.
  bool get isEmpty => byTarget.isEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FormattingSettings && mapEquals(other.byTarget, byTarget);

  @override
  int get hashCode => mapHash(byTarget);
}

const Set<String> _knownTargets = {
  'chord',
  'chorus',
  'footer',
  'grid',
  'tab',
  'label',
  'toc',
  'text',
  'title',
};

const Map<String, String> _formattingAliases = {
  'cf': 'chordfont',
  'cs': 'chordsize',
  'tf': 'textfont',
  'ts': 'textsize',
};

/// Returns the formatting target + property when [name] is a known
/// font/size/colour directive, or `null` otherwise.
///
/// The accepted target set is closed: `chord`, `chorus`, `footer`,
/// `grid`, `tab`, `label`, `toc`, `text`, `title`. Names ending in
/// `font` / `size` / `colour` / `color` for any other target are
/// treated as unrelated directives and ignored — this avoids
/// misinterpreting custom or future directives that happen to share a
/// suffix. Both `colour` and the American `color` spelling are
/// accepted on input; the returned property is always `colour`.
({String target, String property})? matchFormattingDirective(String name) {
  final canonical = _formattingAliases[name] ?? name;
  for (final suffix in const ['font', 'size', 'colour', 'color']) {
    if (canonical.endsWith(suffix)) {
      final target = canonical.substring(0, canonical.length - suffix.length);
      if (_knownTargets.contains(target)) {
        return (
          target: target,
          property: suffix == 'color' ? 'colour' : suffix,
        );
      }
    }
  }
  return null;
}

/// Reduces a stream of [Directive]s into a [FormattingSettings].
///
/// Only directives matching [matchFormattingDirective] (i.e. font/size/
/// colour for the known target set) contribute; everything else is
/// ignored without diagnostic since the same directive may carry
/// meaning for another consumer.
///
/// Directives carrying a selector contribute when the selector polarity
/// matches [includeSelected] — bare directives always apply, positive
/// `-sel` only when `sel` is in the set, and negative `-!sel` (or legacy
/// `+sel`) only when it is not.
FormattingSettings reduceFormatting(
  Iterable<Directive> directives, {
  Set<String> includeSelected = const {},
}) {
  final values = <String, _FormattingValues>{};
  for (final d in directives) {
    final match = matchFormattingDirective(d.name);
    if (match == null || !_applies(d, includeSelected)) continue;
    for (final target in _affectedTargets(match.target)) {
      values
          .putIfAbsent(target, _FormattingValues.new)
          .apply(match.property, d.value ?? '');
    }
  }
  return FormattingSettings(
    byTarget: Map.unmodifiable({
      for (final MapEntry(:key, :value) in values.entries)
        if (!value.current.isEmpty) key: value.current,
    }),
  );
}

bool _applies(Directive directive, Set<String> selectors) {
  if (directive.selector == null) return true;
  final active = selectors.contains(directive.selector);
  // A selector always comes with a positive or negative polarity.
  return directive.polarity == Polarity.negative ? !active : active;
}

/// "The chorus properties depend on the text settings"
/// (https://www.chordpro.org/chordpro/directives-props_chorus_legacy/).
List<String> _affectedTargets(String target) =>
    target == 'text' ? const ['text', 'chorus'] : [target];

/// The values that one target got so far. An empty directive takes the last
/// one back: "back to the previous (or default) value"
/// (https://www.chordpro.org/chordpro/directives-props_text_legacy/).
class _FormattingValues {
  final List<({String family, String? size})> _fonts = [];
  final List<String> _sizes = [];
  final List<String> _colours = [];

  FormattingProps get current => FormattingProps(
        font: _fonts.lastOrNull?.family,
        size: _sizes.lastOrNull,
        colour: _colours.lastOrNull,
      );

  void apply(String property, String value) {
    switch (property) {
      case 'font':
        _applyFont(value);
      case 'size':
        _applyTo(_sizes, value);
      case 'colour':
        _applyTo(_colours, value);
    }
  }

  /// "`{textfont: sans 13}` sets both the font family and the size", and
  /// taking it back takes back both (Song.pm:2552).
  void _applyFont(String value) {
    if (value.isEmpty) {
      if (_fonts.isEmpty) return;
      if (_fonts.removeLast().size != null) _applyTo(_sizes, '');
      return;
    }
    final match = _fontWithSizeRe.firstMatch(value);
    final size = match?.group(2);
    _fonts.add((family: match?.group(1) ?? value, size: size));
    if (size != null) _sizes.add(size);
  }

  static void _applyTo(List<String> values, String value) {
    if (value.isNotEmpty) {
      values.add(value);
    } else if (values.isNotEmpty) {
      values.removeLast();
    }
  }
}

final RegExp _fontWithSizeRe = RegExp(r'^(.*\S)\s+(\d+(?:\.\d+)?)$');
