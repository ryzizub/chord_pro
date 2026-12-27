/// Parses a `key=value` attribute string per ChordPro `parse_kv`
/// semantics.
///
/// Values may be quoted with `"` or `'` to embed whitespace. In a quoted
/// value `\n` is a new line and a backslash before any other character
/// gives that character (`Utils.pm:145`). Unquoted values terminate at the
/// next whitespace.
///
/// A word without `=` is a switch: `border` is `border=1`, and `noborder`,
/// `no-border` and `no_border` are `border=0` (`Utils.pm:158`).
///
/// When [defaultKey] is non-null, an [input] that does not start with
/// `key=value` is, as a whole, the value of [defaultKey]
/// (`Utils.pm:119`). `{start_of_verse: Verse 1 of x=2}` has the label
/// `Verse 1 of x=2`, and `{start_of_grid: 4x4}` the shape `4x4`. Quotes
/// around the whole value are left out.
///
/// When [fileKey] is non-null, a first word that is not `key=value` is the
/// value of [fileKey], and the attributes follow it. A backslash stays in
/// the value of [fileKey] unless a quote or a backslash follows it, because
/// `"C:\Users\Me\Documents\myimage.png"` is a valid name.
/// Spec: https://www.chordpro.org/chordpro/directives-image/
///
/// Returns a fresh map; the caller owns it.
Map<String, String> parseKv(
  String input, {
  String? defaultKey,
  String? fileKey,
}) {
  final text = input.trim();
  if (text.isEmpty) return {};
  if (defaultKey != null && !_startsWithPair.hasMatch(text)) {
    return {defaultKey: _withoutQuotes(text)};
  }

  final out = <String, String>{};
  var i = 0;
  if (fileKey != null && !_startsWithKey.hasMatch(text)) {
    final file = _readValue(text, 0, isFileName: true);
    out[fileKey] = file.value;
    i = file.end;
  }
  while (i < text.length) {
    if (_isBlank(text.codeUnitAt(i))) {
      i++;
      continue;
    }
    final keyStart = i;
    i = _findKeyEnd(text, keyStart);
    final key = text.substring(keyStart, i).toLowerCase();
    if (i < text.length && text.codeUnitAt(i) == 0x3D) {
      final parsed = _readValue(text, i + 1, isFileName: key == fileKey);
      out[key] = parsed.value;
      i = parsed.end;
    } else {
      final negated = _negatedWord.firstMatch(key)?.group(1);
      out[negated ?? key] = negated == null ? '1' : '0';
    }
  }
  return out;
}

final RegExp _negatedWord = RegExp(r'^no[-_]?(.+)$');
final RegExp _startsWithKey = RegExp(r'^\w+=');
final RegExp _startsWithPair = RegExp(r'''^\w+=(?:['"]|[-+]?\d|\w)''');

bool _isBlank(int c) => c == 0x20 || c == 0x09;

bool _isQuote(int c) => c == 0x22 || c == 0x27;

/// Index of the first `=` or whitespace at or after [start], or the end
/// of [s].
int _findKeyEnd(String s, int start) {
  var i = start;
  while (i < s.length) {
    final c = s.codeUnitAt(i);
    if (c == 0x3D || _isBlank(c)) break;
    i++;
  }
  return i;
}

class _ValueRead {
  _ValueRead(this.value, this.end);
  final String value;
  final int end;
}

/// Reads the quoted or unquoted value of [s] at [start].
_ValueRead _readValue(String s, int start, {bool isFileName = false}) {
  if (start >= s.length) return _ValueRead('', start);
  final quote = s.codeUnitAt(start);
  if (!_isQuote(quote)) {
    final end = _findUnquotedEnd(s, start);
    return _ValueRead(s.substring(start, end), end);
  }
  final buffer = StringBuffer();
  var i = start + 1;
  while (i < s.length) {
    final c = s.codeUnitAt(i);
    if (c == quote) return _ValueRead(buffer.toString(), i + 1);
    if (c == 0x5C && i + 1 < s.length) {
      buffer.write(_unescape(s[i + 1], isFileName: isFileName));
      i += 2;
      continue;
    }
    buffer.writeCharCode(c);
    i++;
  }
  return _ValueRead(buffer.toString(), i);
}

/// The text that a backslash and the character [next] stand for.
String _unescape(String next, {required bool isFileName}) {
  if (isFileName) {
    final isEscape = next == r'\' || _isQuote(next.codeUnitAt(0));
    return isEscape ? next : '\\$next';
  }
  return next == 'n' ? '\n' : next;
}

int _findUnquotedEnd(String s, int start) {
  for (var i = start; i < s.length; i++) {
    if (_isBlank(s.codeUnitAt(i))) return i;
  }
  return s.length;
}

/// [text] without the quotes when one pair of them stands around all of it.
String _withoutQuotes(String text) {
  final quote = text.codeUnitAt(0);
  if (!_isQuote(quote) || text.length < 2) return text;
  if (text.codeUnitAt(text.length - 1) != quote) return text;
  final value = _readValue(text, 0);
  return value.end == text.length ? value.value : text;
}
