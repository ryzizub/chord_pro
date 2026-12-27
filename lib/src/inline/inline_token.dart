import 'package:chord_pro/src/chord/chord.dart';
import 'package:chord_pro/src/directive/directive.dart';
import 'package:chord_pro/src/source/source_span.dart';
import 'package:chord_pro/src/util/equality.dart';

/// Base class for tokens produced by the inline tokenizer.
sealed class InlineToken {
  const InlineToken({required this.span});

  /// Where in the source this token lives.
  final SourceSpan span;
}

/// Plain lyric text.
final class TextToken extends InlineToken {
  /// Creates a new [TextToken].
  const TextToken({required this.text, required super.span});

  /// The text content.
  final String text;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextToken && other.text == text && other.span == span;

  @override
  int get hashCode => Object.hash(text, span);

  @override
  String toString() => 'TextToken($text)';
}

/// A `[chord]` token.
///
/// A bracket usually holds one [chord]. It may also hold several [chords]
/// (`[G C]`), or none when its text is not about chords (`[Chorus]`). Markup,
/// parentheses and remarks around a chord stay in [raw]: `[<b>(C)</b>]` has
/// the chord `C`.
final class ChordToken extends InlineToken {
  /// Creates a new [ChordToken].
  const ChordToken({
    required this.raw,
    required this.chord,
    required super.span,
    List<Chord>? chords,
  }) : _chords = chords;

  /// Original text inside the brackets (without the brackets).
  final String raw;

  /// The chord in the bracket, or `null` when there is none or more than one.
  final Chord? chord;

  final List<Chord>? _chords;

  /// Every chord in the bracket, in the order of [raw]. Unmodifiable.
  List<Chord> get chords =>
      _chords ?? List.unmodifiable([if (chord != null) chord!]);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChordToken &&
          other.raw == raw &&
          other.chord == chord &&
          listEquals(other.chords, chords) &&
          other.span == span;

  @override
  int get hashCode => Object.hash(raw, chord, Object.hashAll(chords), span);

  @override
  String toString() => 'ChordToken($raw)';
}

/// A `[*marker]` annotation token.
final class AnnotationToken extends InlineToken {
  /// Creates a new [AnnotationToken].
  const AnnotationToken({required this.text, required super.span});

  /// Annotation text (without the leading `*`).
  final String text;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AnnotationToken && other.text == text && other.span == span;

  @override
  int get hashCode => Object.hash(text, span);

  @override
  String toString() => 'AnnotationToken($text)';
}

/// A `[^]` chord-recall token (ChordPro 6.070, experimental).
///
/// Inside a lyric or grid line, `[^]` means "recall the next chord from
/// the active chord-change set (`cc`)" rather than spelling out a chord
/// name. The parser emits this dedicated token type so that renderers can
/// implement the recall semantics without inspecting the raw string.
///
/// Spec: <https://www.chordpro.org/chordpro/ChordChanges/>
final class ChordRecallToken extends InlineToken {
  /// Creates a new [ChordRecallToken].
  const ChordRecallToken({required super.span});

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ChordRecallToken && other.span == span;

  @override
  int get hashCode => span.hashCode;

  @override
  String toString() => 'ChordRecallToken()';
}

/// An inline `{…}` directive inside a lyric line.
final class InlineDirectiveToken extends InlineToken {
  /// Creates a new [InlineDirectiveToken].
  const InlineDirectiveToken({
    required this.directive,
    required super.span,
  });

  /// The parsed directive.
  final Directive directive;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InlineDirectiveToken &&
          other.directive == directive &&
          other.span == span;

  @override
  int get hashCode => Object.hash(directive, span);

  @override
  String toString() => 'InlineDirectiveToken($directive)';
}
