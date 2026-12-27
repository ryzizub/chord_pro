import 'package:chord_pro/src/ast/transpose_qualifier.dart';
import 'package:chord_pro/src/chord/key_name.dart';
import 'package:chord_pro/src/diagnostic/diagnostic.dart';
import 'package:chord_pro/src/directive/directive.dart';
import 'package:chord_pro/src/util/equality.dart';
import 'package:chord_pro/src/util/falsy.dart';

/// Structured metadata collected from a song's directives.
///
/// Every field has a safe empty default so callers can read without
/// null-guarding. Unknown or user-defined metadata lands in [other].
class Metadata {
  /// Creates a new [Metadata].
  const Metadata({
    this.titles = const [],
    this.sortTitles = const [],
    this.subtitles = const [],
    this.artists = const [],
    this.sortArtists = const [],
    this.composers = const [],
    this.lyricists = const [],
    this.arrangers = const [],
    this.copyright,
    this.copyrights = const [],
    this.album,
    this.albums = const [],
    this.year,
    this.keys = const [],
    this.times = const [],
    this.tempos = const [],
    this.duration,
    this.capo,
    this.transpose,
    this.transposeQualifier = TransposeQualifier.none,
    this.columns,
    this.tags = const [],
    this.other = const {},
  });

  // Copies [source] with what a transposition changes replaced. A generative
  // constructor must initialize every final field or the library fails
  // to compile, so a new field cannot be silently dropped from copies.
  // Reached from outside this library through [MetadataCopy].
  Metadata._copy(
    Metadata source, {
    required this.keys,
    required this.capo,
    required this.transpose,
    required this.transposeQualifier,
  })  : titles = source.titles,
        sortTitles = source.sortTitles,
        subtitles = source.subtitles,
        artists = source.artists,
        sortArtists = source.sortArtists,
        composers = source.composers,
        lyricists = source.lyricists,
        arrangers = source.arrangers,
        copyright = source.copyright,
        copyrights = source.copyrights,
        album = source.album,
        albums = source.albums,
        year = source.year,
        times = source.times,
        tempos = source.tempos,
        duration = source.duration,
        columns = source.columns,
        tags = source.tags,
        other = source.other;

  /// Titles (`{title}` / `{t}`). A song may declare more than one.
  final List<String> titles;

  /// Sort titles (`{sorttitle}`).
  ///
  /// Per `directives-sorttitle/`, when a song has multiple titles there
  /// must be one `sorttitle` for each `title`, in matching source order.
  final List<String> sortTitles;

  /// Subtitles (`{subtitle}` / `{st}`).
  final List<String> subtitles;

  /// Performing artists (`{artist}`).
  final List<String> artists;

  /// Sort artists (`{sortartist}`).
  ///
  /// Per `directives-sortartist/`, when a song has multiple artists
  /// there must be one `sortartist` for each `artist`, in matching
  /// source order.
  final List<String> sortArtists;

  /// Composers (`{composer}`).
  final List<String> composers;

  /// Lyricists (`{lyricist}`).
  final List<String> lyricists;

  /// Arrangers (`{arranger}`).
  final List<String> arrangers;

  /// Value of the last `{copyright}`, stored verbatim. See [copyrights]
  /// for all of them.
  final String? copyright;

  /// Copyrights (`{copyright}`) in source order.
  final List<String> copyrights;

  /// Value of the last `{album}`, stored verbatim. See [albums] for all of
  /// them.
  final String? album;

  /// Albums (`{album}`) in source order. Multi-valued per
  /// `directives-album/`.
  final List<String> albums;

  /// Publication year.
  final int? year;

  /// Song keys (`{key}`). Multi-valued per `directives-key/`: each
  /// `{key}` declaration applies from its position onward. The first
  /// entry is the song's primary key; later entries are modulations.
  final List<String> keys;

  /// Time signatures (`{time}`). Multi-valued per `directives-time/`:
  /// each `{time}` declaration applies from its position onward.
  final List<String> times;

  /// Tempos in BPM (`{tempo}`). Multi-valued per `directives-tempo/`:
  /// each `{tempo}` declaration applies from its position onward.
  final List<int> tempos;

  /// Duration of the song as written: a number of seconds (`268`) or a time
  /// (`4:28`). See [durationValue] for the decoded form.
  final String? duration;

  /// Capo fret number.
  final int? capo;

  /// Convenience accessor for the first `{sorttitle}`.
  String? get sortTitle => sortTitles.isEmpty ? null : sortTitles.first;

  /// Convenience accessor for the first `{sortartist}`.
  String? get sortArtist => sortArtists.isEmpty ? null : sortArtists.first;

  /// Convenience accessor for the primary `{key}` (first declared).
  String? get key => keys.isEmpty ? null : keys.first;

  /// Convenience accessor for the primary `{time}` (first declared).
  String? get time => times.isEmpty ? null : times.first;

  /// Convenience accessor for the primary `{tempo}` (first declared).
  int? get tempo => tempos.isEmpty ? null : tempos.first;

  /// The decoded [duration]: `268` and `4:28` are the same.
  ///
  /// Reads a number of seconds, `minutes:seconds` and
  /// `hours:minutes:seconds`. Returns `null` when there is no duration or
  /// when it has another form.
  /// Spec: https://www.chordpro.org/chordpro/directives-duration/
  Duration? get durationValue {
    final match = _durationRe.firstMatch(duration ?? '');
    if (match == null) return null;
    return Duration(
      hours: int.parse(match.group(1) ?? '0'),
      minutes: int.parse(match.group(2) ?? '0'),
      milliseconds: (double.parse(match.group(3)!) * 1000).round(),
    );
  }

  /// Transposition in semitones (`{transpose: N}`).
  ///
  /// Captures the value declared in source. Use `Song.transposed` to
  /// apply it to chord tokens.
  final int? transpose;

  /// Optional postfix qualifier on the transpose value (`s`/`f`/`k`
  /// or their aliases `#`/`b`/`♯`/`♭`).
  ///
  /// Defaults to [TransposeQualifier.none] when no qualifier is
  /// present. The `k` qualifier was added in ChordPro 6.100.
  final TransposeQualifier transposeQualifier;

  /// Number of layout columns (`{columns: N}` / `{col: N}`).
  ///
  /// Holds the last value when the song changes it more than once. Since
  /// ChordPro 6.110 each `{columns}` applies from the point where it is
  /// used, so lay a song out from its `LineKind.columns` lines instead.
  final int? columns;

  /// Free-form tags (`{tag}`), preserved in source order.
  final List<String> tags;

  /// Unknown / custom metadata. Keys are lowercased.
  final Map<String, List<String>> other;

  /// Whether no metadata fields were populated.
  bool get isEmpty =>
      titles.isEmpty &&
      sortTitles.isEmpty &&
      subtitles.isEmpty &&
      artists.isEmpty &&
      sortArtists.isEmpty &&
      composers.isEmpty &&
      lyricists.isEmpty &&
      arrangers.isEmpty &&
      copyright == null &&
      copyrights.isEmpty &&
      album == null &&
      albums.isEmpty &&
      year == null &&
      keys.isEmpty &&
      times.isEmpty &&
      tempos.isEmpty &&
      duration == null &&
      capo == null &&
      transpose == null &&
      columns == null &&
      tags.isEmpty &&
      other.isEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Metadata) return false;
    return listEquals(other.titles, titles) &&
        listEquals(other.sortTitles, sortTitles) &&
        listEquals(other.subtitles, subtitles) &&
        listEquals(other.artists, artists) &&
        listEquals(other.sortArtists, sortArtists) &&
        listEquals(other.composers, composers) &&
        listEquals(other.lyricists, lyricists) &&
        listEquals(other.arrangers, arrangers) &&
        listEquals(other.copyrights, copyrights) &&
        listEquals(other.albums, albums) &&
        listEquals(other.keys, keys) &&
        listEquals(other.times, times) &&
        listEquals(other.tempos, tempos) &&
        listEquals(other.tags, tags) &&
        other.copyright == copyright &&
        other.album == album &&
        other.year == year &&
        other.duration == duration &&
        other.capo == capo &&
        other.transpose == transpose &&
        other.transposeQualifier == transposeQualifier &&
        other.columns == columns &&
        mapOfListsEquals(other.other, this.other);
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
        Object.hashAll(titles),
        Object.hashAll(sortTitles),
        Object.hashAll(subtitles),
        Object.hashAll(artists),
        Object.hashAll(sortArtists),
        Object.hashAll(composers),
        Object.hashAll(lyricists),
        Object.hashAll(arrangers),
        Object.hashAll(copyrights),
        Object.hashAll(albums),
        Object.hashAll(keys),
        Object.hashAll(times),
        Object.hashAll(tempos),
        Object.hashAll(tags),
        copyright,
        album,
        year,
        duration,
        capo,
        transpose,
        transposeQualifier,
        columns,
        mapOfListsHash(other),
      ]);
}

/// Internal copy helper for [Metadata]; deliberately not exported from
/// the public barrel.
extension MetadataCopy on Metadata {
  /// Returns a copy of this [Metadata] with [keys] replaced.
  Metadata copyWith({required List<String> keys}) => Metadata._copy(
        this,
        keys: keys,
        capo: capo,
        transpose: transpose,
        transposeQualifier: transposeQualifier,
      );

  /// Returns a copy of this [Metadata] with [keys] replaced and without the
  /// transposition. With [decapo] the capo is left out too.
  Metadata resolvedWith({required List<String> keys, required bool decapo}) =>
      Metadata._copy(
        this,
        keys: keys,
        capo: decapo ? null : capo,
        transpose: null,
        transposeQualifier: TransposeQualifier.none,
      );
}

/// The digits are limited, so that every number fits an [int].
final RegExp _durationRe = RegExp(
  r'^T?(?:(?:(\d{1,9}):)?(\d{1,9}):)?(\d{1,9}(?:\.\d+)?)$',
);

/// Known metadata directive names plus their short-form aliases.
///
/// Kept internal — callers read [Metadata] fields instead.
const Map<String, String> _metadataAliases = {
  't': 'title',
  'st': 'subtitle',
  'col': 'columns',
};

const Set<String> _listMetadataNames = {
  'title',
  'subtitle',
  'artist',
  'composer',
  'lyricist',
  'arranger',
  'copyright',
  'album',
  'tag',
};

const Set<String> _intMetadataNames = {
  'year',
  'tempo',
  'capo',
  'transpose',
  'columns',
};

// Names auto-generated by the renderer at runtime. They cannot be set
// from user `{meta:}` directives — collisions are silently dropped so
// downstream renderers see only their own derived values.
//
// Reference: `Song.pm` lines 2117–2164 (auto-generated meta) plus
// `chordpro-configuration-format-strings/` (full reserved namespace).
const Set<String> _reservedAutogeneratedNames = {
  // Key / transposition.
  '_key',
  'key.print',
  'key.sound',
  'key_actual',
  'key_from',
  // Runtime build identity.
  'chordpro',
  'chordpro.version',
  'chordpro.songsource',
  'today',
  // Layout / page.
  'page',
  'pageno',
  'pages',
  'pagerange',
  'page.class',
  'page.side',
  // Song / index / chord stats.
  'songindex',
  'songsource',
  'chords',
  'numchords',
  // Instrument / user (auto-populated from the active config).
  'instrument',
  'instrument.type',
  'instrument.description',
  'tuning',
  'user',
  'user.name',
  'user.fullname',
};

// `{transpose: N}` accepts an optional postfix qualifier per the
// reference parser (`Transpose.pm:114`):
// `^([-+]?\d+)(?:([s#♯])|([fb♭])|([k]))?$`. We accept `s`/`f`/`k` plus
// their `#`/`b` ASCII aliases and the `♯`/`♭` glyph aliases.
/// The digits are limited, so that the number fits an [int].
final RegExp _transposeRe =
    RegExp(r'^([-+]?\d{1,9})([sfk#b♯♭])?$', caseSensitive: false);

/// Metadata whose last value is also kept as it is written.
const Set<String> _scalarMetadataNames = {
  'copyright',
  'album',
  'duration',
};

/// Multi-valued positional metadata (lists in source order).
///
/// - `sorttitle` / `sortartist` per `directives-sorttitle/` and
///   `directives-sortartist/`: one entry per `title` / `artist`.
/// - `time` per `directives-time/`: each declaration applies from its
///   position onward.
const Set<String> _multiValuedMetadataNames = {
  'sorttitle',
  'sortartist',
  'time',
};

final RegExp _digits = RegExp(r'^\d+$');
final RegExp _brackets = RegExp(r'[\[\]]');

/// Parses the value of `{columns: N}`, or returns `null` when it is not
/// made of digits only, the form the reference implementation accepts
/// (`Song.pm:2384`).
int? parseColumnCount(String value) =>
    _digits.hasMatch(value) ? int.tryParse(value) : null;

/// Parses the value of `{transpose: N}` with its optional letter, or returns
/// `null` when it is not of that form.
({int semitones, TransposeQualifier qualifier})? parseTranspose(String value) {
  final m = _transposeRe.firstMatch(value);
  if (m == null) return null;
  return (
    semitones: int.parse(m.group(1)!),
    qualifier: switch (m.group(2)?.toLowerCase()) {
      's' || '#' || '♯' => TransposeQualifier.sharps,
      'f' || 'b' || '♭' => TransposeQualifier.flats,
      'k' => TransposeQualifier.followKey,
      _ => TransposeQualifier.none,
    },
  );
}

/// The values that a metadata [value] holds; an empty one holds none. With
/// [autosplit] it is split at `; ` (`chordpro-configuration-generic/`,
/// `Song.pm:2242`).
List<String> splitMetadataValue(String value, {required bool autosplit}) => [
      for (final item in autosplit ? value.split('; ') : [value])
        if (item.trim().isNotEmpty) item.trim(),
    ];

/// The key that a `{key}` with this [value] sets, without the brackets of
/// `{key: [C]}`.
///
/// Of several values it is the first one that names a key, where the
/// reference implementation stops reading (`Song.pm:2259`). When none does, it
/// is the first one as written. Returns `null` for an empty [value].
String? readKeyValue(String value, {required bool autosplit}) {
  final items = splitMetadataValue(value, autosplit: autosplit);
  if (items.isEmpty) return null;
  return items
      .firstWhere(isKeyName, orElse: () => items.first)
      .replaceAll(_brackets, '');
}

/// Reduces a stream of [Directive]s into a typed [Metadata].
///
/// Directives whose name is not recognised as metadata are ignored; the
/// assembler is responsible for passing only metadata-bearing directives
/// (including those desugared from `{meta: key value}`).
///
/// A selector on a directive is not looked at: whether it applies depends on
/// the metadata declared before it, so the assembler passes only the
/// directives that do (ADR 0012).
///
/// When [autosplit] is `true`, a value is split at `; ` into several
/// values, so `{artist: A; B}` names two artists. `{title}` and
/// `{subtitle}` stay whole, but `{meta: title A; B}` does not
/// (`Song.pm:2220`, `Song.pm:2242`). A `{key}` takes only the first value
/// that names a key. An item without a value adds nothing.
///
/// When [diagnostics] is supplied, a warning is appended for every
/// directive that wants a whole number but was given something else
/// (`{capo: high}`), instead of dropping it in silence.
Metadata reduceMetadata(
  Iterable<Directive> directives, {
  bool autosplit = true,
  List<Diagnostic>? diagnostics,
}) {
  final builder = _MetadataBuilder(diagnostics, autosplit: autosplit);
  for (final d in directives) {
    if (d.isCustomExtension) continue;
    final value = d.value;
    if (value == null) continue;
    builder.add(d, _metadataAliases[d.name] ?? d.name, value);
  }
  return builder.build();
}

/// The metadata items declared so far, as a selector sees them.
///
/// "Selection will succeed if this item exists and has a 'true' value
/// (i.e., not empty, zero, `false` or `null`)"
/// (https://www.chordpro.org/chordpro/chordpro-directives/).
class DeclaredMetadata {
  /// Creates an empty set of items. [autosplit] is that of [reduceMetadata].
  DeclaredMetadata({required this.autosplit});

  /// Whether a value is split at `; `.
  final bool autosplit;

  final _values = <String, String>{};

  /// Adds the item that the metadata directive [d] declares, if any.
  void add(Directive d) {
    final name = _metadataAliases[d.name] ?? d.name;
    if (d.isCustomExtension || _isNoItem(name)) return;
    final values = _split(d, name, d.value ?? '', autosplit: autosplit);
    if (values.isEmpty) return;
    // A selector looks at the first value (Song.pm:1572). There is only one
    // capo: a `{capo: 0}` takes it off.
    if (name == 'capo') _values.remove(name);
    _values.putIfAbsent(name, () => values.first);
  }

  /// Whether the item [name] exists and has a true value.
  bool isTrue(String name) =>
      _values.containsKey(name) && !isFalsy(_values[name]);
}

/// Whether [name] is a setting or a reserved name and not an item.
bool _isNoItem(String name) =>
    name == 'transpose' ||
    name == 'columns' ||
    _reservedAutogeneratedNames.contains(name);

/// The values that [value] holds; an empty one holds none.
Iterable<String> _split(
  Directive d,
  String name,
  String value, {
  required bool autosplit,
}) {
  final isWhole = !d.fromMeta && (name == 'title' || name == 'subtitle');
  return splitMetadataValue(value, autosplit: autosplit && !isWhole);
}

/// Mutable accumulator behind [reduceMetadata]; [build] freezes it into
/// an immutable [Metadata].
class _MetadataBuilder {
  _MetadataBuilder(this.diagnostics, {required this.autosplit});

  final List<Diagnostic>? diagnostics;
  final bool autosplit;

  final titles = <String>[];
  final sortTitles = <String>[];
  final subtitles = <String>[];
  final artists = <String>[];
  final sortArtists = <String>[];
  final composers = <String>[];
  final lyricists = <String>[];
  final arrangers = <String>[];
  final copyrights = <String>[];
  final albums = <String>[];
  final tags = <String>[];
  final keys = <String>[];
  final times = <String>[];
  final tempos = <int>[];
  final other = <String, List<String>>{};
  String? copyright;
  String? album;
  int? year;
  String? duration;
  int? capo;
  int? transpose;
  TransposeQualifier transposeQualifier = TransposeQualifier.none;
  int? columns;

  /// Folds one directive, already alias-resolved to [name], into the
  /// accumulated state.
  void add(Directive d, String name, String value) {
    // The two settings have one value each and no list to split.
    if (name == 'columns') return _setInt(d, name, value);
    if (value.isEmpty) return;
    if (name == 'transpose') return _setTranspose(d, value);
    if (name == 'key') return _addKey(value);
    if (_scalarMetadataNames.contains(name)) _setScalar(name, value);
    for (final item in _split(d, name, value, autosplit: autosplit)) {
      _addItem(d, name, item);
    }
  }

  void _addKey(String value) {
    final key = readKeyValue(value, autosplit: autosplit);
    if (key != null) keys.add(key);
  }

  void _addItem(Directive d, String name, String value) {
    if (_listMetadataNames.contains(name)) {
      _addListValue(name, value);
    } else if (_multiValuedMetadataNames.contains(name)) {
      _addMultiValue(name, value);
    } else if (_intMetadataNames.contains(name)) {
      _setInt(d, name, value);
    } else if (!_isStoredElsewhere(name)) {
      (other[name] ??= []).add(value);
    }
  }

  /// Whether an item [name] stays out of [other]: it has a field of its own
  /// or its name is reserved.
  bool _isStoredElsewhere(String name) =>
      _scalarMetadataNames.contains(name) ||
      _reservedAutogeneratedNames.contains(name);

  void _addListValue(String name, String value) {
    switch (name) {
      case 'title':
        titles.add(value);
      case 'subtitle':
        subtitles.add(value);
      case 'artist':
        artists.add(value);
      case 'composer':
        composers.add(value);
      case 'lyricist':
        lyricists.add(value);
      case 'arranger':
        arrangers.add(value);
      case 'copyright':
        copyrights.add(value);
      case 'album':
        albums.add(value);
      case 'tag':
        tags.add(value);
    }
  }

  void _addMultiValue(String name, String value) {
    switch (name) {
      case 'sorttitle':
        sortTitles.add(value);
      case 'sortartist':
        sortArtists.add(value);
      case 'time':
        times.add(value);
    }
  }

  void _setScalar(String name, String value) {
    switch (name) {
      case 'copyright':
        copyright = value;
      case 'album':
        album = value;
      case 'duration':
        duration = value;
    }
  }

  void _setTranspose(Directive d, String value) {
    final parsed = parseTranspose(value);
    if (parsed == null) {
      _invalidNumber(d, 'transpose', value);
      return;
    }
    transpose = parsed.semitones;
    transposeQualifier = parsed.qualifier;
  }

  void _setInt(Directive d, String name, String value) {
    final n = name == 'columns' ? parseColumnCount(value) : int.tryParse(value);
    if (n == null) {
      _invalidNumber(d, name, value);
      return;
    }
    switch (name) {
      case 'year':
        year = n;
      case 'tempo':
        tempos.add(n);
      case 'capo':
        capo = n;
      case 'columns':
        columns = n;
    }
  }

  void _invalidNumber(Directive d, String name, String value) {
    diagnostics?.add(
      Diagnostic(
        severity: DiagnosticSeverity.warning,
        code: DiagnosticCode.invalidNumericValue,
        message: '{$name} expects a whole number, got "$value".',
        span: d.span,
      ),
    );
  }

  Metadata build() => Metadata(
        titles: List.unmodifiable(titles),
        sortTitles: List.unmodifiable(sortTitles),
        subtitles: List.unmodifiable(subtitles),
        artists: List.unmodifiable(artists),
        sortArtists: List.unmodifiable(sortArtists),
        composers: List.unmodifiable(composers),
        lyricists: List.unmodifiable(lyricists),
        arrangers: List.unmodifiable(arrangers),
        copyright: copyright,
        copyrights: List.unmodifiable(copyrights),
        album: album,
        albums: List.unmodifiable(albums),
        year: year,
        keys: List.unmodifiable(keys),
        times: List.unmodifiable(times),
        tempos: List.unmodifiable(tempos),
        duration: duration,
        capo: capo,
        transpose: transpose,
        transposeQualifier: transposeQualifier,
        columns: columns,
        tags: List.unmodifiable(tags),
        other: Map.unmodifiable(
          {
            for (final e in other.entries)
              e.key: List<String>.unmodifiable(e.value),
          },
        ),
      );
}
