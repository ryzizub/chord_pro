import 'package:chord_pro/src/assembler/assembler.dart';
import 'package:chord_pro/src/ast/song.dart';
import 'package:chord_pro/src/diagnostic/parse_result.dart';
import 'package:chord_pro/src/source/preprocessor.dart';

/// Public entry point for parsing ChordPro documents.
class ChordPro {
  const ChordPro._();

  /// Parses [source] and returns every song it contains plus diagnostics.
  ///
  /// Documents are split on `{new_song}` / `{ns}`; an empty document
  /// still yields a single empty [Song].
  ///
  /// [selectors] names the conditional selectors that should be treated
  /// as active: the instrument and the user. A selector is also active when
  /// the song declares a metadata item of that name with a true value before
  /// the directive, so `{comment-artist: …}` applies after `{artist: X}`.
  /// A directive with a positive selector (`{title-print}`) applies only
  /// when the selector is active; one with a negative selector
  /// (`{title-print!}`, or legacy `{title-!print}` and `{title+print}`) only
  /// when it is not.
  /// Spec: <https://www.chordpro.org/chordpro/chordpro-directives/>
  ///
  /// [altBrackets] mirrors the `parser.altbrackets` configuration: when
  /// set to a two-character pair (e.g. `«»`), those characters are read
  /// as chord brackets.
  ///
  /// The rewrite is applied to lyric lines only. Directive values and
  /// verbatim bodies (`tab`, `grid`, `abc`, `ly`, `svg`, `textblock`,
  /// `grille`) keep the characters verbatim, so a song that uses `«»`
  /// as quotation marks in a `{title}` or inside a tab block is not
  /// mangled. Throws [ArgumentError] when the pair is not exactly two
  /// characters.
  ///
  /// [notesMode] mirrors the `settings.notes` configuration option: when
  /// `true`, lowercase `a`–`g` are accepted as letter-system chord roots.
  ///
  /// [strict] mirrors `settings.strict`: when `true`, a warning is emitted
  /// for each song that lacks a `{key}` directive. Defaults to `false`,
  /// consistent with the ChordPro 6.100 change that made forgiving the
  /// built-in default.
  ///
  /// [metadataAutosplit] mirrors `metadata.autosplit`: when `true`, the
  /// default of the format, a metadata value is split at `; `, so
  /// `{artist: A; B}` names two artists. `{title}` and `{subtitle}` are not
  /// split.
  ///
  /// [preprocessors] mirrors the `parser.preprocess` ChordPro configuration
  /// option. Each [Preprocessor] is applied to every physical source line
  /// (in list order) before the scanner processes it. Use this to implement
  /// custom line-level rewrites — for example, normalising alternate chord
  /// spellings or stripping proprietary markup.
  static ParseResult parse(
    String source, {
    Set<String> selectors = const {},
    String? altBrackets,
    bool notesMode = false,
    bool strict = false,
    bool metadataAutosplit = true,
    List<Preprocessor> preprocessors = const [],
  }) {
    _validateAltBrackets(altBrackets);
    return assemble(
      source,
      selectors: selectors,
      notesMode: notesMode,
      strict: strict,
      metadataAutosplit: metadataAutosplit,
      preprocessors: preprocessors,
      altBrackets: altBrackets,
    );
  }

  /// Convenience wrapper that returns the first song of [source].
  static Song parseSong(
    String source, {
    Set<String> selectors = const {},
    String? altBrackets,
    bool notesMode = false,
    bool strict = false,
    bool metadataAutosplit = true,
    List<Preprocessor> preprocessors = const [],
  }) =>
      parse(
        source,
        selectors: selectors,
        altBrackets: altBrackets,
        notesMode: notesMode,
        strict: strict,
        metadataAutosplit: metadataAutosplit,
        preprocessors: preprocessors,
      ).songs.first;
}

void _validateAltBrackets(String? pair) {
  if (pair == null) return;
  if (pair.runes.length != 2) {
    throw ArgumentError.value(
      pair,
      'altBrackets',
      'must be exactly two characters',
    );
  }
}
