import 'package:chord_pro/src/directive/directive.dart';
import 'package:chord_pro/src/source/raw_line.dart';
import 'package:chord_pro/src/source/source_span.dart';

/// Result of attempting to parse a single `{…}` directive off a line.
class DirectiveMatch {
  /// Creates a [DirectiveMatch].
  const DirectiveMatch({required this.directive, required this.end});

  /// The parsed directive.
  final Directive directive;

  /// Index one past the closing `}` in the source line.
  final int end;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DirectiveMatch &&
          other.directive == directive &&
          other.end == end;

  @override
  int get hashCode => Object.hash(directive, end);
}

/// Parses the directive that spans the whole [line].
///
/// A directive line starts with `{` and ends with `}`, so the directive
/// runs to the last `}`: `{c: a } b}` is one comment, `a } b`, and
/// `{c: a}{c: b}` is one directive too. Spaces and colons before the name
/// are ignored (`Song.pm:1519`).
/// Spec: https://www.chordpro.org/chordpro/chordpro-introduction/
///
/// Returns `null` if the line has anything but whitespace outside the
/// `{…}`, or if the directive has no name.
Directive? parseDirectiveLine(RawLine line) {
  final text = line.text;
  final start = text.length - text.trimLeft().length;
  final end = text.trimRight().length - 1;
  if (end <= start) return null;
  if (text.codeUnitAt(start) != 0x7B) return null;
  if (text.codeUnitAt(end) != 0x7D) return null;
  final inner = text.substring(start + 1, end);
  return _directive(line, inner.replaceFirst(_beforeName, ''), start, end);
}

final RegExp _beforeName = RegExp(r'^[:\s]+');

/// Parses a directive starting at [offset] (0-based) in [line].
///
/// The character at [offset] must be `{`. The directive closes at the
/// first `}` that no backslash escapes, so text may follow it. Returns
/// `null` if the directive is malformed (no closing `}`, empty name, …).
DirectiveMatch? parseDirectiveAt(RawLine line, int offset) {
  final text = line.text;
  if (offset >= text.length || text.codeUnitAt(offset) != 0x7B) return null;

  // Find closing brace, honouring `\}` escapes inside the value.
  var end = -1;
  for (var i = offset + 1; i < text.length; i++) {
    final ch = text.codeUnitAt(i);
    if (ch == 0x5C && i + 1 < text.length) {
      i++;
      continue;
    }
    if (ch == 0x7D) {
      end = i;
      break;
    }
  }
  if (end < 0) return null;

  final directive =
      _directive(line, text.substring(offset + 1, end), offset, end);
  if (directive == null) return null;
  return DirectiveMatch(directive: directive, end: end + 1);
}

/// Builds the directive with the text [inner] between the braces at
/// [start] and [end] (0-based) of [line], or `null` if it has no name.
Directive? _directive(RawLine line, String inner, int start, int end) {
  final parsed = _parseInner(inner);
  if (parsed == null) return null;
  return Directive(
    name: parsed.name,
    selector: parsed.selector,
    polarity: parsed.polarity,
    value: parsed.value,
    span: SourceSpan(
      line: line.number,
      column: start + 1,
      length: end - start + 1,
    ),
  );
}

class _Parsed {
  _Parsed(this.name, this.selector, this.polarity, this.value);
  final String name;
  final String? selector;
  final Polarity polarity;
  final String? value;
}

_Parsed? _parseInner(String inner) {
  // Split name[±selector] from optional value on first ':' or whitespace.
  final splitAt = _findHeadEnd(inner);
  final String head;
  String? value;
  if (splitAt < 0) {
    head = inner.trim();
  } else {
    head = inner.substring(0, splitAt).trim();
    value = inner.substring(splitAt).replaceFirst(_separator, '').trim();
  }
  if (head.isEmpty) return null;
  return _splitSelector(head, value);
}

/// What stands between the name of a directive and its value: "a colon :
/// and/or whitespace". A second colon belongs to the value, so `{c: :)}` has
/// the value `:)`.
/// Spec: https://www.chordpro.org/chordpro/chordpro-directives/
final RegExp _separator = RegExp(r'^\s*:?');

/// Index of the first `:`, space or tab in [inner], or -1 if none.
int _findHeadEnd(String inner) {
  for (var i = 0; i < inner.length; i++) {
    final ch = inner.codeUnitAt(i);
    if (ch == 0x3A || ch == 0x20 || ch == 0x09) return i;
  }
  return -1;
}

// Split selector off head.
// Spec form (ChordPro reference): `name-selector` (positive) or
// `name-selector!` (negative — `!` is *postfixed* to the selector).
// For backward compatibility this parser also accepts two non-spec
// forms used by earlier releases of this library:
// `name-!selector` (prefix `!`) and the legacy `name+selector`.
_Parsed _splitSelector(String head, String? value) {
  final sep = _selectorSeparator(head);
  if (sep <= 0) return _Parsed(head.toLowerCase(), null, Polarity.none, value);
  final (:selector, :negated) = _readSelector(head, sep);
  if (selector.isEmpty) {
    return _Parsed(head.toLowerCase(), null, Polarity.none, value);
  }
  return _Parsed(
    head.substring(0, sep).trim().toLowerCase(),
    selector.toLowerCase(),
    negated ? Polarity.negative : Polarity.positive,
    value,
  );
}

/// Index of the first `-` or `+` in [head], or -1 if neither occurs.
int _selectorSeparator(String head) {
  final dash = head.indexOf('-');
  final plus = head.indexOf('+');
  if (dash < 0) return plus;
  if (plus < 0) return dash;
  return dash < plus ? dash : plus;
}

/// Reads the selector after the separator at [sep], stripping a `!`
/// negation marker.
({String selector, bool negated}) _readSelector(String head, int sep) {
  var sel = head.substring(sep + 1).trim();
  final isLegacyPlus = head.codeUnitAt(sep) == 0x2B;
  var negated = isLegacyPlus;
  // Spec form: trailing `!` on the selector.
  if (sel.length > 1 && sel.endsWith('!')) {
    sel = sel.substring(0, sel.length - 1).trim();
    negated = true;
  }
  // Non-spec leading `!` retained for backward compatibility.
  if (!isLegacyPlus && sel.startsWith('!')) {
    sel = sel.substring(1).trim();
    negated = true;
  }
  return (selector: sel, negated: negated);
}
