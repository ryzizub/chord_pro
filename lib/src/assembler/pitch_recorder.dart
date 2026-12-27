import 'package:chord_pro/src/ast/metadata.dart';
import 'package:chord_pro/src/ast/song_pitch.dart';
import 'package:chord_pro/src/ast/transpose_qualifier.dart';
import 'package:chord_pro/src/directive/directive.dart';
import 'package:chord_pro/src/source/source_span.dart';

/// Follows the `{key}`, `{capo}` and `{transpose}` directives of one song.
class PitchRecorder {
  /// The state after each directive that changed it, in source order.
  final changes = <SongPitch>[];

  /// What each open `{transpose}` goes back to when it is cancelled.
  final _cancelled = <SongPitch>[];

  SongPitch get _current => changes.isEmpty ? const SongPitch() : changes.last;

  /// Records [directive], whose selector must apply, when it changes the
  /// pitch. A value that cannot be read is left to the metadata reduction,
  /// which reports it.
  ///
  /// With [autosplit] a value is split like that of any other metadata.
  void add(Directive directive, {required bool autosplit}) {
    final value = directive.value ?? '';
    switch (directive.name) {
      case 'key':
        final key = readKeyValue(value, autosplit: autosplit);
        if (key != null) _change(directive.span, key: key);
      case 'capo':
        // `{capo: 0}` takes the capo off. The reference implementation
        // ignores it (Song.pm:2325). Of several values the last one counts.
        final capo = splitMetadataValue(value, autosplit: autosplit)
            .map(int.tryParse)
            .whereType<int>()
            .lastOrNull;
        if (capo != null) _change(directive.span, capo: capo);
      case 'transpose':
        // `{meta: transpose 2}` is metadata only: the reference
        // implementation transposes in `dir_transpose` (Song.pm:2431).
        if (!directive.fromMeta) _addTranspose(directive.span, value);
    }
  }

  /// Applies a `{transpose}` (`directives-transpose/`, Song.pm:2431).
  void _addTranspose(SourceSpan span, String value) {
    if (value.isEmpty) {
      final before =
          _cancelled.isEmpty ? const SongPitch() : _cancelled.removeLast();
      _change(
        span,
        transposition: before.transposition,
        transposeQualifier: before.transposeQualifier,
      );
      return;
    }
    final parsed = parseTranspose(value);
    if (parsed == null) return;
    final before = _current;
    _cancelled.add(before);
    _change(
      span,
      transposition: before.transposition + parsed.semitones,
      // A value without a letter leaves the letter before it in effect
      // (Chords/Transpose.pm:66).
      transposeQualifier:
          parsed.qualifier == TransposeQualifier.none ? null : parsed.qualifier,
    );
  }

  void _change(
    SourceSpan span, {
    String? key,
    int? capo,
    int? transposition,
    TransposeQualifier? transposeQualifier,
  }) {
    final before = _current;
    changes.add(
      SongPitch(
        span: span,
        key: key ?? before.key,
        capo: capo ?? before.capo,
        transposition: transposition ?? before.transposition,
        transposeQualifier: transposeQualifier ?? before.transposeQualifier,
      ),
    );
  }
}
