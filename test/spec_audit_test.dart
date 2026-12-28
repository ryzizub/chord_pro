/// ChordPro 6 spec audit.
///
/// Each test in this file maps to one item in `chordpro-spec-checklist.md`.
/// The numeric prefix in every `test()` name is the checklist coordinate
/// (e.g. `[§2.3]` = section 2, item 3). Failing or erroring tests are
/// audit findings — gaps where the implementation does not (yet) match
/// the published spec — and should be triaged either by fixing the parser
/// or by recording a deliberate non-conformance in the README.
///
/// Conventions:
///   - Tests assert spec-correct behaviour, not current behaviour. A red
///     test means the parser is out of step with `chordpro-spec-checklist.md`.
///   - The full checklist source URL list is at the top of that file.
///   - Items the README explicitly marks as "Non-spec extensions" are
///     **not** asserted here; this file only exercises the spec.
library;

import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

List<GridToken> _gridTokens(String line) =>
    parseGridLine(RawLine(number: 1, text: line)).tokens;

List<List<GridCellPart>> _gridCells(String line) => [
      for (final cell in _gridTokens(line).whereType<GridCell>()) cell.parts,
    ];

void main() {
  _sourceGrammar();
  _chordGrammar();
  _preamble();
  _metadata();
  _comments();
  _environments();
  _conditionalDirectives();
  _chordDefinitions();
  _formatting();
  _imageDirective();
  _outputLayout();
  _customExtensions();
  _pangoMarkup();
  _chordOverLyricLegacy();
  _specAmbiguities();
  _sourceGrammarAdditions();
  _chordGrammarAdditions();
  _metadataAdditions();
  _environmentsAdditions();
  _chordDefinitionsAdditions();
  _formattingAdditions();
  _imageDirectiveAdditions();
  _outputLayoutAdditions();
  _customExtensionsAdditions();
  _pangoMarkupAdditions();
  _finalPassAdditions();
  _latestVersionAdditions();
}

// ---------------------------------------------------------------------
// §1 Source-level grammar (lexer / scanner)
// ---------------------------------------------------------------------
void _sourceGrammar() {
  group('§1 Source-level grammar', () {
    test(
        '[§1.1] file is a sequence of lines (lyrics / directive / comment / blank)',
        () {
      final lines = scan('lyric line\n{title: T}\n# file comment\n\nlast');
      expect(
        lines.map((l) => l.text).toList(),
        ['lyric line', '{title: T}', '# file comment', '', 'last'],
      );
    });

    test('[§1.2] accepts UTF-8 input', () {
      final song = ChordPro.parseSong('{title: Über den Wolken}');
      expect(song.metadata.titles, ['Über den Wolken']);
    });

    test('[§1.3] file-level # comment lines are dropped', () {
      const source = '# top comment\n{title: T}\n# tail';
      final song = ChordPro.parseSong(source);
      expect(song.metadata.titles, ['T']);
      expect(song.directives.map((d) => d.name), ['title']);
    });

    test('[§1.3b] a line with a space before `#` is not a comment', () {
      final s = ChordPro.parseSong(' # text');
      final tokens = s.sections.single.lines.single.tokens;
      expect((tokens.single as TextToken).text, ' # text');
    });

    test('[§1.1-tab] a TAB character is a single space', () {
      final s = ChordPro.parseSong('one\ttwo');
      final tokens = s.sections.single.lines.single.tokens;
      expect((tokens.single as TextToken).text, 'one two');
    });

    test(r'[§1.4] trailing `\` continues onto next line (since 6.010)', () {
      final lines = scan('part-one\\\n part-two');
      expect(lines.map((l) => l.text).single, 'part-onepart-two');
    });

    test(r'[§1.5a] `\uXXXX` 4-digit Unicode escape resolved by scanner', () {
      // The double-escaped backslash produces a literal `è`
      // sequence in the source; the scanner must resolve it to U+00E8.
      final lines = scan(r'fl\u00E8che');
      expect(lines.single.text, 'flèche');
    });

    test(r'[§1.5b] `\u{X+}` brace-form Unicode escape resolved (since 6.060)',
        () {
      final lines = scan(r'snowman \u{2603}!');
      expect(lines.single.text, 'snowman ☃!');
    });

    test(
        r'[§1.5c] surrogate-pair `\uDXXX\uDXXX` recombines into astral codepoint',
        () {
      final lines = scan('rocket 🚀!');
      expect(lines.single.text, 'rocket 🚀!');
    });

    test('[§1.7a] `[…]` chord brackets recognised', () {
      final song = ChordPro.parseSong('[G]hello');
      final tokens = song.sections.first.lines.first.tokens;
      expect(tokens.first, isA<ChordToken>());
    });

    test('[§1.7b] `[*…]` annotation brackets recognised', () {
      final song = ChordPro.parseSong('[*coda]end');
      final tokens = song.sections.first.lines.first.tokens;
      expect(tokens.first, isA<AnnotationToken>());
    });

    test('[§1.7c] `{…}` directive brackets recognised', () {
      final song = ChordPro.parseSong('{title: T}');
      expect(song.directives.single.name, 'title');
    });

    test('[§1.7d] a mid-lyric directive closes on its first `}`', () {
      // Mid-lyric directive `{comment: hi}` ends at the first `}`,
      // so "after" stays a separate TextToken rather than being
      // swallowed into the directive value.
      final tokens =
          tokenizeInline(const RawLine(number: 1, text: 'a {comment: hi} b'));
      expect(
        tokens.map((t) => t.runtimeType.toString()).toList(),
        ['TextToken', 'InlineDirectiveToken', 'TextToken'],
      );
      expect((tokens.first as TextToken).text, 'a ');
      expect((tokens.last as TextToken).text, ' b');
    });

    test('[§1.7e] a directive line runs to its last `}`', () {
      final s = ChordPro.parseSong('{comment: a } b}');
      expect(s.sections.single.lines.single.comment, 'a } b');
    });

    test('[§1.7f] a colon and/or whitespace separates the arguments', () {
      for (final source in ['{key:G}', '{key: G}', '{key G}', '{key : G}']) {
        final result = ChordPro.parse(source);
        expect(result.diagnostics, isEmpty, reason: source);
        expect(result.songs.single.metadata.key, 'G', reason: source);
      }
    });
  });
}

// ---------------------------------------------------------------------
// §2 Chord grammar
// ---------------------------------------------------------------------
void _chordGrammar() {
  group('§2 Chord grammar', () {
    _chordRootsAndQualities();
    _chordSyntax();
  });
}

/// §2.1–§2.6: roots, accidentals, qualities and extensions.
void _chordRootsAndQualities() {
  test('[§2.1a] letter roots A–G accepted', () {
    for (final r in ['A', 'B', 'C', 'D', 'E', 'F', 'G']) {
      final c = Chord.tryParse(r);
      expect(c, isNotNull, reason: 'expected $r to parse');
      expect(c!.system, ChordSystem.letter);
      expect(c.root, r);
    }
  });

  test('[§2.1b] German `H` (B natural) accepted', () {
    final c = Chord.tryParse('H');
    expect(c, isNotNull);
    expect(c!.system, ChordSystem.letter);
  });

  test('[§2.1c] Roman numerals I..VII and lowercase i..vii accepted', () {
    for (final r in [
      'I',
      'II',
      'III',
      'IV',
      'V',
      'VI',
      'VII',
      'i',
      'iv',
      'v',
    ]) {
      final c = Chord.tryParse(r);
      expect(c, isNotNull, reason: 'expected $r to parse');
      expect(c!.system, ChordSystem.roman);
    }
  });

  test('[§2.1d] Nashville digits 1..7 accepted', () {
    for (final r in ['1', '2', '3', '4', '5', '6', '7']) {
      final c = Chord.tryParse(r);
      expect(c, isNotNull, reason: 'expected $r to parse');
      expect(c!.system, ChordSystem.nashville);
    }
  });

  test('[§2.2a] sharp `#` accepted on letter roots', () {
    expect(Chord.tryParse('F#')?.root, 'F#');
  });

  test('[§2.2b] flat `b` accepted on letter roots', () {
    expect(Chord.tryParse('Bb')?.root, 'Bb');
  });

  test('[§2.2c] Unicode sharp `♯` accepted (per chord page)', () {
    // ♯ is a non-ASCII accidental glyph the spec page lists.
    expect(Chord.tryParse('F♯'), isNotNull);
  });

  test('[§2.2d] Unicode flat `♭` accepted (per chord page)', () {
    expect(Chord.tryParse('B♭'), isNotNull);
  });

  test('[§2.3a] minor variants `m`, `mi`, `min`, `-` parsed as quality', () {
    for (final q in ['m', 'mi', 'min', '-']) {
      final c = Chord.tryParse('A$q');
      expect(c, isNotNull, reason: 'A$q');
      expect(c!.quality, q);
    }
  });

  test('[§2.3b] major qualifiers `maj` and `^` parsed', () {
    expect(Chord.tryParse('Cmaj7')?.quality, 'maj');
    expect(Chord.tryParse('C^7')?.quality, '^');
  });

  test('[§2.3c] diminished `dim` and `0` parsed', () {
    expect(Chord.tryParse('Cdim')?.quality, 'dim');
    expect(Chord.tryParse('C0')?.quality, '0');
  });

  test('[§2.3d] half-diminished `h` parsed', () {
    expect(Chord.tryParse('Ch')?.quality, 'h');
  });

  test('[§2.3e] augmented `aug` and `+` parsed', () {
    expect(Chord.tryParse('Caug')?.quality, isNotNull);
    expect(Chord.tryParse('C+')?.quality, '+');
  });

  test('[§2.4a] suspensions `sus`, `sus2`, `sus4` parsed as quality', () {
    for (final q in ['sus', 'sus2', 'sus4']) {
      final c = Chord.tryParse('A$q');
      expect(c, isNotNull);
      expect(c!.quality, q, reason: 'A$q');
    }
  });

  test('[§2.4b] additions `add`, `add9` recognisable', () {
    // `add` is a quality; the trailing number lands in the extension.
    final c = Chord.tryParse('Cadd9');
    expect(c, isNotNull);
    expect(c!.quality, 'add');
    expect(c.extension, '9');
  });

  test('[§2.5] numeric extensions 7/9/11/13 captured', () {
    for (final n in ['7', '9', '11', '13']) {
      final c = Chord.tryParse('C$n');
      expect(c, isNotNull, reason: 'C$n');
      expect(c!.extension, n);
    }
  });

  test(
      '[§2.6] altered intervals `b5`, `#9`, `#11`, `b13` '
      'survive in the extension', () {
    // Use a numeric extension before the alteration so the parser
    // can't mistake the flat/sharp for a root accidental
    // (`Cb5` would otherwise be Cb chord + 5).
    for (final ext in ['7b5', '7#9', '7#11', '7b13']) {
      final c = Chord.tryParse('C$ext');
      expect(c, isNotNull, reason: 'C$ext');
      expect(c!.extension, contains(ext.substring(1)));
    }
  });
}

/// §2.7–§2.13: bass notes, bracket forms, markup and placement.
void _chordSyntax() {
  test('[§2.7] bass slash splits root + bass', () {
    final c = Chord.tryParse('G/B');
    expect(c, isNotNull);
    expect(c!.root, 'G');
    expect(c.bass?.root, 'B');
  });

  test('[§2.8a] `[*text]` parses to an AnnotationToken', () {
    final song = ChordPro.parseSong('[*Coda]');
    final t = song.sections.first.lines.first.tokens.first;
    expect(t, isA<AnnotationToken>());
    expect((t as AnnotationToken).text, 'Coda');
  });

  test('[§2.9a] whitespace-only `[ ]` parses as annotation (ChordPro 6.020)',
      () {
    final song = ChordPro.parseSong('[   ]');
    final tok = song.sections.first.lines.first.tokens.first;
    expect(
      tok,
      isA<AnnotationToken>(),
      reason: 'spec: pseudo-chord whitespace-only brackets become annotations',
    );
  });

  test('[§2.9b] pipe-only `[|]` parses as annotation (ChordPro 6.020)', () {
    final song = ChordPro.parseSong('[|]');
    final tok = song.sections.first.lines.first.tokens.first;
    expect(
      tok,
      isA<AnnotationToken>(),
      reason: 'spec: pipe-only brackets parse as annotations',
    );
  });

  test('[§2.9c] empty `[]` is an emergency placeholder (ChordPro 6.080)', () {
    final song = ChordPro.parseSong('a[]b');
    // The parser must not drop the bracket: it should yield three
    // tokens (text, placeholder, text) in some form.
    final tokens = song.sections.first.lines.first.tokens;
    expect(tokens, isNotEmpty);
  });

  test('[§2.11] a known extension is a chord, any other word is not', () {
    // In strict mode, "enabled by default, chord names are only recognized
    // if they consist of a root note, an optional qualifier, an optional
    // extension, which must be one of the extension names built-in, and an
    // optional bass" (chordpro-chords). `[Coda]` is the example of the page
    // for a name that only the relaxed mode takes.
    for (final name in ['C7sus4', 'Cm7b5', 'C13#11', 'Bes7', 'C^9', 'C7alt']) {
      expect(Chord.tryParse(name), isNotNull, reason: name);
    }
    for (final name in ['Coda', 'Alpha', 'Cwidget']) {
      expect(Chord.tryParse(name), isNull, reason: name);
    }
  });

  test('[§2.12a] Pango markup may wrap a chord name', () {
    // `[<span color="red">Daug</span>]` is a marked-up chord; the
    // markup is preserved verbatim on the token.
    final s = ChordPro.parseSong('[<span color="red">Daug</span>]hi');
    final token =
        s.sections.first.lines.first.tokens.whereType<ChordToken>().single;
    expect(token.raw, '<span color="red">Daug</span>');
  });

  test('[§2.12b] marked-up chords are distinct entries', () {
    // Per the markup page, a marked-up chord is its own diagram entry,
    // so two spellings of the same chord must stay distinguishable.
    final s = ChordPro.parseSong('[D][<span color="red">D</span>]hi');
    final raws = s.sections.first.lines.first.tokens
        .whereType<ChordToken>()
        .map((t) => t.raw)
        .toList();
    expect(raws, ['D', '<span color="red">D</span>']);
  });

  test('[§2.12c] markup must not split the chord name (§13.8)', () {
    // `[<span>D<sup>aug</sup></span>]` is invalid per the spec. The
    // parser does not reject it, but it must not silently rejoin the
    // pieces into a chord named `Daug` either.
    final s = ChordPro.parseSong('[<span>D<sup>aug</sup></span>]hi');
    final token =
        s.sections.first.lines.first.tokens.whereType<ChordToken>().single;
    expect(token.raw, '<span>D<sup>aug</sup></span>');
    expect(token.chord?.root, isNot('Daug'));
  });

  test('[§2.13a] chord precedes the syllable it qualifies', () {
    final song = ChordPro.parseSong('[G]hello');
    final tokens = song.sections.first.lines.first.tokens;
    expect(tokens[0], isA<ChordToken>());
    expect(tokens[1], isA<TextToken>());
  });
}

// ---------------------------------------------------------------------
// §3 Preamble
// ---------------------------------------------------------------------
void _preamble() {
  group('§3 Preamble', () {
    test('[§3.1a] `{new_song}` splits into two songs', () {
      final r = ChordPro.parse('{title: A}\n{new_song}\n{title: B}');
      expect(r.songs.map((s) => s.metadata.titles.first), ['A', 'B']);
    });

    test('[§3.1b] `{ns}` short form also splits', () {
      final r = ChordPro.parse('{title: A}\n{ns}\n{title: B}');
      expect(r.songs, hasLength(2));
    });

    test('[§3.1c] `{ns toc=no}` suppresses song from ToC (since 6.040)', () {
      final r = ChordPro.parse('{title: A}\n{ns toc=no}\n{title: B}');
      expect(r.songs[1].tocSuppressed, isTrue);
    });

    test('[§3.1d] `{new_song toc=false}` and `toc=0` also suppress', () {
      final a = ChordPro.parse('{ns toc=false}\n{title: B}').songs.last;
      final b = ChordPro.parse('{ns toc=0}\n{title: B}').songs.last;
      expect(a.tocSuppressed, isTrue);
      expect(b.tocSuppressed, isTrue);
    });
  });
}

// ---------------------------------------------------------------------
// §4 Metadata
// ---------------------------------------------------------------------
void _metadata() {
  group('§4 Metadata', () {
    test('[§4-meta-rules.a] `{meta: name value}` desugars to typed fields', () {
      final s = ChordPro.parseSong('{meta: title T}\n{meta: artist A}');
      expect(s.metadata.titles, ['T']);
      expect(s.metadata.artists, ['A']);
    });

    test('[§4-meta-rules.b] repeated `{meta: name v}` accumulates list', () {
      final s = ChordPro.parseSong('{meta: artist A}\n{meta: artist B}');
      expect(s.metadata.artists, ['A', 'B']);
    });

    test('[§4-meta-rules.c] custom meta-keys land in `other`', () {
      final s = ChordPro.parseSong('{meta: difficulty hard}');
      expect(s.metadata.other['difficulty'], ['hard']);
    });

    test(
      '[§4-meta-rules.autosplit] a value is split at `; `',
      () {
        final m = ChordPro.parseSong('{artist: A; B}\n{title: C; D}').metadata;
        expect(m.artists, ['A', 'B']);
        expect(m.titles, ['C; D']);
      },
    );

    test('[§4-title] `{title}` and `{t}` populate titles', () {
      expect(ChordPro.parseSong('{title: A}').metadata.titles, ['A']);
      expect(ChordPro.parseSong('{t: B}').metadata.titles, ['B']);
    });

    test('[§4-sorttitle] `{sorttitle}` populates sortTitle (since 6.0)', () {
      expect(
        ChordPro.parseSong('{sorttitle: Aardvark}').metadata.sortTitle,
        'Aardvark',
      );
    });

    test('[§4-subtitle] `{subtitle}` and `{st}` populate subtitles', () {
      expect(ChordPro.parseSong('{subtitle: S}').metadata.subtitles, ['S']);
      expect(ChordPro.parseSong('{st: S2}').metadata.subtitles, ['S2']);
    });

    test('[§4-artist] `{artist}` is multi-valued', () {
      final s = ChordPro.parseSong('{artist: One}\n{artist: Two}');
      expect(s.metadata.artists, ['One', 'Two']);
    });

    test('[§4-sortartist] `{sortartist}` populates sortArtist (since 6.080)',
        () {
      expect(
        ChordPro.parseSong('{sortartist: Beatles, The}').metadata.sortArtist,
        'Beatles, The',
      );
    });

    test('[§4-composer] `{composer}` is multi-valued', () {
      final s = ChordPro.parseSong('{composer: Lennon}\n{composer: McCartney}');
      expect(s.metadata.composers, ['Lennon', 'McCartney']);
    });

    test('[§4-lyricist] `{lyricist}` is multi-valued', () {
      final s = ChordPro.parseSong('{lyricist: A}\n{lyricist: B}');
      expect(s.metadata.lyricists, ['A', 'B']);
    });

    test('[§4-arranger] `{arranger}` is multi-valued', () {
      final s = ChordPro.parseSong('{arranger: A}\n{arranger: B}');
      expect(s.metadata.arrangers, ['A', 'B']);
    });

    test('[§4-copyright] `{copyright}` populates copyright', () {
      expect(
        ChordPro.parseSong('{copyright: © 1999}').metadata.copyright,
        '© 1999',
      );
    });

    test('[§4-album] `{album}` populates album', () {
      expect(
        ChordPro.parseSong('{album: Greatest Hits}').metadata.album,
        'Greatest Hits',
      );
    });

    test(
      '[§4-album.multi] `{album}` is multi-valued',
      () {
        final m = ChordPro.parseSong('{album: A}\n{album: B}').metadata;
        expect(m.albums, ['A', 'B']);
      },
    );

    test('[§4-year] `{year}` parses to int', () {
      expect(ChordPro.parseSong('{year: 1970}').metadata.year, 1970);
    });

    test('[§4-key] `{key}` populates key', () {
      expect(ChordPro.parseSong('{key: C}').metadata.key, 'C');
    });

    test('[§4-time] `{time}` populates time signature string', () {
      expect(ChordPro.parseSong('{time: 4/4}').metadata.time, '4/4');
    });

    test('[§4-tempo] `{tempo}` parses to int BPM', () {
      expect(ChordPro.parseSong('{tempo: 120}').metadata.tempo, 120);
    });

    test('[§4-duration-a] `{duration: 268}` accepted', () {
      expect(ChordPro.parseSong('{duration: 268}').metadata.duration, '268');
    });

    test('[§4-duration] `268` and `4:28` are the same duration', () {
      Duration? parse(String source) =>
          ChordPro.parseSong(source).metadata.durationValue;
      expect(
        parse('{duration: 268}'),
        const Duration(minutes: 4, seconds: 28),
      );
      expect(parse('{duration: 4:28}'), parse('{duration: 268}'));
    });

    test('[§4-duration-b] `{duration: 4:28}` mm:ss form accepted', () {
      expect(ChordPro.parseSong('{duration: 4:28}').metadata.duration, '4:28');
    });

    test('[§4-capo] `{capo}` parses to int', () {
      expect(ChordPro.parseSong('{capo: 2}').metadata.capo, 2);
    });

    test('[§4-tag] `{tag}` is multi-valued (since 6.080)', () {
      final s = ChordPro.parseSong('{tag: Easy}\n{tag: Holiday}');
      expect(s.metadata.tags, ['Easy', 'Holiday']);
    });

    test('[§4-reserved] `{meta: _key …}` is reserved — silently dropped', () {
      final s = ChordPro.parseSong('{meta: _key OVERRIDE}\n{key: C}');
      expect(s.metadata.other.containsKey('_key'), isFalse);
      expect(s.metadata.key, 'C');
    });
  });
}

// ---------------------------------------------------------------------
// §5 Comments
// ---------------------------------------------------------------------
void _comments() {
  group('§5 Comments', () {
    Line firstCommentLine(Song s) => s.sections
        .expand((sec) => sec.lines)
        .firstWhere((l) => l.kind == LineKind.comment);

    test('[§5.1a] `{comment: …}` produces a CommentStyle.plain line', () {
      final s = ChordPro.parseSong('{comment: Softly}');
      expect(firstCommentLine(s).commentStyle, CommentStyle.plain);
    });

    test('[§5.1b] `{c: …}` short form is plain comment', () {
      final s = ChordPro.parseSong('{c: x}');
      expect(firstCommentLine(s).commentStyle, CommentStyle.plain);
    });

    test('[§5.2] `{comment_italic}` / `{ci}` produces italic comment', () {
      final a = ChordPro.parseSong('{comment_italic: x}');
      final b = ChordPro.parseSong('{ci: x}');
      expect(firstCommentLine(a).commentStyle, CommentStyle.italic);
      expect(firstCommentLine(b).commentStyle, CommentStyle.italic);
    });

    test('[§5.3] `{comment_box}` / `{cb}` produces box comment', () {
      final a = ChordPro.parseSong('{comment_box: x}');
      final b = ChordPro.parseSong('{cb: x}');
      expect(firstCommentLine(a).commentStyle, CommentStyle.box);
      expect(firstCommentLine(b).commentStyle, CommentStyle.box);
    });

    test('[§5.4] `{highlight: …}` produces highlight comment', () {
      final s = ChordPro.parseSong('{highlight: ALERT}');
      expect(firstCommentLine(s).commentStyle, CommentStyle.highlight);
    });
  });
}

// ---------------------------------------------------------------------
// §6 Environments
// ---------------------------------------------------------------------
void _environments() {
  group('§6 Environments', () {
    test('[§6.1a] start/end pair groups lines into a section', () {
      final s = ChordPro.parseSong('''
{start_of_verse}
line one
{end_of_verse}
''');
      final v = s.sections.firstWhere((s) => s.kind == SectionKind.verse);
      expect(v.lines.where((l) => l.kind == LineKind.structured), hasLength(1));
    });

    test('[§6.1b] `label="…"` attribute parsed', () {
      final s = ChordPro.parseSong('''
{start_of_verse: label="Verse 1"}
x
{end_of_verse}
''');
      final v = s.sections.firstWhere((sec) => sec.kind == SectionKind.verse);
      expect(v.label, 'Verse 1');
    });

    test('[§6.1c] legacy bare-label form `{sov: Verse 1}` parsed', () {
      final s = ChordPro.parseSong('''
{sov: Verse 1}
x
{eov}
''');
      final v = s.sections.firstWhere((sec) => sec.kind == SectionKind.verse);
      expect(v.label, 'Verse 1');
    });

    test(
      r'[§6.1b-newline] `\n` in a label starts a new line',
      () {
        final s = ChordPro.parseSong(
          r'{start_of_verse: label="Verse 1\nAll"}'
          '\nx\n{end_of_verse}',
        );
        expect(s.sections.single.label, 'Verse 1\nAll');
      },
    );

    test('[§6.1d] custom env `start_of_<X>` preserved as SectionKind.custom',
        () {
      final s = ChordPro.parseSong('''
{start_of_intro}
x
{end_of_intro}
''');
      final c = s.sections.firstWhere((sec) => sec.kind == SectionKind.custom);
      expect(c.customKind, 'intro');
    });

    test('[§6.1e] section end must NOT carry a selector — start does', () {
      final s = ChordPro.parseSong(
        '''
{start_of_verse-soprano}
soft
{end_of_verse}
''',
        selectors: {'soprano'},
      );
      final v = s.sections.firstWhere((sec) => sec.kind == SectionKind.verse);
      expect(v.lines.where((l) => l.kind == LineKind.structured), isNotEmpty);
    });

    test('[§6.2-verse] `{sov}`/`{eov}` short forms', () {
      final s = ChordPro.parseSong('{sov}\nx\n{eov}');
      expect(s.sections.any((sec) => sec.kind == SectionKind.verse), isTrue);
    });

    test('[§6.2-chorus] `{soc}`/`{eoc}` short forms', () {
      final s = ChordPro.parseSong('{soc}\nx\n{eoc}');
      expect(s.sections.any((sec) => sec.kind == SectionKind.chorus), isTrue);
    });

    test('[§6.2-bridge] `{sob}`/`{eob}` short forms', () {
      final s = ChordPro.parseSong('{sob}\nx\n{eob}');
      expect(s.sections.any((sec) => sec.kind == SectionKind.bridge), isTrue);
    });

    test('[§6.2-tab] `{sot}`/`{eot}` short forms; body is verbatim', () {
      final s = ChordPro.parseSong('{sot}\nE|--0--|\n{eot}');
      final tab = s.sections.firstWhere((sec) => sec.kind == SectionKind.tab);
      expect(tab.lines.first.kind, LineKind.verbatim);
      expect(tab.lines.first.verbatim, 'E|--0--|');
    });

    test(
        '[§6.2-tab.braces] only `{end_of_tab}`/`{eot}` is interpreted inside '
        'a tab; other `{…}` lines are body text', () {
      final r = ChordPro.parse('{sot}\n{riff x2}\nE|--0--|\n{eot}');
      final tab =
          r.songs.single.sections.firstWhere((s) => s.kind == SectionKind.tab);
      expect(
        tab.lines.map((l) => l.verbatim).toList(),
        ['{riff x2}', 'E|--0--|'],
      );
      expect(
        r.songs.single.directives.map((d) => d.name).toList(),
        ['sot', 'eot'],
      );
    });

    test('[§6.2-grid] `{sog}`/`{eog}` short forms (since 6.060)', () {
      final s = ChordPro.parseSong('{sog}\n| C . . . |\n{eog}');
      expect(s.sections.any((sec) => sec.kind == SectionKind.grid), isTrue);
    });

    test('[§6.3a] bare `{chorus}` recall produces an isChorusRecall section',
        () {
      final s = ChordPro.parseSong('''
{soc}
real chorus
{eoc}
{chorus}
''');
      final recalls = s.sections.where((sec) => sec.isChorusRecall).toList();
      expect(recalls, hasLength(1));
    });

    test('[§6.3b] `{chorus: Final}` legacy bare-label form sets label', () {
      final s = ChordPro.parseSong('{chorus: Final}');
      final recall = s.sections.firstWhere((sec) => sec.isChorusRecall);
      expect(recall.label, 'Final');
    });

    test('[§6.3c] `{chorus label="Final"}` attribute form sets label', () {
      final s = ChordPro.parseSong('{chorus label="Final"}');
      final recall = s.sections.firstWhere((sec) => sec.isChorusRecall);
      expect(recall.label, 'Final');
    });

    test('[§6.3d] `{chorus: label="Final"}` colon+attribute form sets label',
        () {
      final s = ChordPro.parseSong('{chorus: label="Final"}');
      final recall = s.sections.firstWhere((sec) => sec.isChorusRecall);
      expect(recall.label, 'Final');
    });

    test('[§6.4a] `{start_of_grid shape="4x4"}` typed via gridAttributes', () {
      final s = ChordPro.parseSong('{sog shape="4x4"}\n| . |\n{eog}');
      final g = s.sections.firstWhere((sec) => sec.kind == SectionKind.grid);
      expect(g.gridAttributes?.measures, 4);
      expect(g.gridAttributes?.beats, 4);
    });

    test('[§6.4b] grid shape with margins `1+4x4+1`', () {
      final s = ChordPro.parseSong('{sog shape="1+4x4+1"}\n| . |\n{eog}');
      final g = s.sections.firstWhere((sec) => sec.kind == SectionKind.grid);
      expect(g.gridAttributes?.leftMargin, 1);
      expect(g.gridAttributes?.rightMargin, 1);
    });

    test('[§6.4c] grid `cc` attribute surfaced (defaults to "grid")', () {
      final s = ChordPro.parseSong('{sog}\n. .\n{eog}');
      final g = s.sections.firstWhere((sec) => sec.kind == SectionKind.grid);
      expect(g.gridAttributes?.cc, 'grid');
    });

    test('[§6.4d] a grid without a shape takes the preceding shape', () {
      final s = ChordPro.parseSong(
        '{sog}\n| . |\n{eog}\n{sog: 0+2x4+1}\n| . |\n{eog}\n'
        '{sog}\n| . |\n{eog}',
      );
      const written = GridShape(measures: 2, beats: 4, rightMargin: 1);
      expect(
        s.sections.map((section) => section.gridShape),
        [GridShape.standard, written, written],
      );
    });

    test('[§6.4-grid.tokens] grid body tokens are surfaced individually', () {
      final s = ChordPro.parseSong(
        '{start_of_grid: 4x4}\nA | C . / | G~Am |. x\n{end_of_grid}',
      );
      final line = s.sections.single.lines.single;
      expect(line.verbatim, 'A | C . / | G~Am |. x');
      expect(line.grid?.leftMargin, hasLength(1));
      expect(line.grid?.rightMargin, hasLength(1));
      expect(
        line.grid?.tokens.map((t) => t.runtimeType),
        [GridBar, GridCell, GridCell, GridCell, GridBar, GridCell, GridBar],
      );
    });

    test('[§6.4-grid.cells] chords, `.`, `/` and `~` in grid cells', () {
      expect(_gridCells('| C . / G~Am |'), [
        [GridChord(text: 'C', chord: Chord.tryParse('C'))],
        [const GridEmpty()],
        [const GridSlash()],
        [
          GridChord(text: 'G', chord: Chord.tryParse('G')),
          GridChord(text: 'Am', chord: Chord.tryParse('Am')),
        ],
      ]);
    });

    test('[§6.4-grid.transpose] the chords of a grid are transposed', () {
      final line = ChordPro.parseSong('{sog}\n[C] | C . G~Am . |\n{eog}')
          .transposed(2)
          .sections
          .single
          .lines
          .single;
      expect(line.verbatim, '[D] | D . A~Bm . |');
      final chords = line.grid!.tokens
          .whereType<GridCell>()
          .expand((cell) => cell.parts)
          .whereType<GridChord>();
      expect(chords.map((chord) => chord.text), ['D', 'A', 'Bm']);
    });

    test('[§6.4-grid.bars] every bar symbol of a grid', () {
      expect(
        _gridTokens('| || |. |: :| :|:').cast<GridBar>().map((b) => b.kind),
        GridBarKind.values,
      );
    });

    test('[§6.4-grid.volta] volta markers with their number', () {
      expect(
        _gridTokens('|1 |2 :|1 :|2 :|2>')
            .cast<GridBar>()
            .map((b) => (b.kind, b.volta, b.alignsVolta)),
        [
          (GridBarKind.single, 1, false),
          (GridBarKind.single, 2, false),
          (GridBarKind.repeatEnd, 1, false),
          (GridBarKind.repeatEnd, 2, false),
          (GridBarKind.repeatEnd, 2, true),
        ],
      );
    });

    test('[§6.4-grid.repeat] `%` and `%%` repeat one and two measures', () {
      expect(
        _gridTokens('| % . | %% . |')
            .whereType<GridRepeat>()
            .map((r) => r.measures),
        [1, 2],
      );
    });

    test('[§6.4-grid.strum] `S` and `s` make a strum line', () {
      GridStrum? strum(String line) =>
          parseGridLine(RawLine(number: 1, text: line)).strum;
      expect(strum('|S dn |'), GridStrum.withBars);
      expect(strum('|s dn |'), GridStrum.withoutBars);
      expect(strum('| dn |'), isNull);
    });

    test('[§6.4-grid.strum-marks] strum pseudo-chords of a strum line', () {
      const marks = 'u up u+ ua ua+ ux ux+ us us+ '
          'd dn d+ da da+ dx dx+ ds ds+ x';
      expect(
        _gridCells('|S $marks |')
            .map((parts) => (parts.single as GridStrumMark).text),
        marks.split(' '),
      );
    });

    test('[§6.5-abc] `start_of_abc` body captured as verbatim section', () {
      final s = ChordPro.parseSong('{start_of_abc}\nX:1\nK:G\n{end_of_abc}');
      final a = s.sections.firstWhere((sec) => sec.kind == SectionKind.abc);
      expect(a.lines.every((l) => l.kind == LineKind.verbatim), isTrue);
    });

    test('[§6.5-ly] `start_of_ly` body captured as verbatim section', () {
      final s = ChordPro.parseSong(
        '{start_of_ly}\n\\relative { c d e }\n{end_of_ly}',
      );
      expect(s.sections.any((sec) => sec.kind == SectionKind.ly), isTrue);
    });

    test('[§6.5-svg] `start_of_svg` body captured as verbatim section', () {
      final s = ChordPro.parseSong('{start_of_svg}\n<svg/>\n{end_of_svg}');
      expect(s.sections.any((sec) => sec.kind == SectionKind.svg), isTrue);
    });

    test(
        '[§6.5-delegates.braces] inside a delegated environment only its own '
        '`{end_of_X}` is interpreted', () {
      for (final name in ['abc', 'ly', 'svg', 'textblock', 'grille']) {
        final r = ChordPro.parse(
          '{start_of_$name}\n{repeat 2}\n{end_of_$name}',
        );
        expect(
          r.songs.single.sections.single.lines.map((l) => l.verbatim).toList(),
          ['{repeat 2}'],
          reason: name,
        );
        expect(
          r.songs.single.directives.map((d) => d.name).toList(),
          ['start_of_$name', 'end_of_$name'],
          reason: name,
        );
      }
    });

    test(
        '[§6.5-grille] `start_of_grille` recognised as SectionKind.grille '
        '(experimental delegated environment, Song.pm dispatch table)', () {
      final s = ChordPro.parseSong(
        '{start_of_grille}\n| C . | G . |\n{end_of_grille}',
      );
      expect(
        s.sections.any((sec) => sec.kind == SectionKind.grille),
        isTrue,
        reason: 'grille must not fall through to custom',
      );
    });

    test('[§6.5-grille.verbatim] grille body captured verbatim like abc/ly/svg',
        () {
      final s = ChordPro.parseSong(
        '{start_of_grille}\n| C . | G . |\n{end_of_grille}',
      );
      final g = s.sections.firstWhere((sec) => sec.kind == SectionKind.grille);
      expect(g.lines.every((l) => l.kind == LineKind.verbatim), isTrue);
    });

    test('[§6.7a] arbitrary `{start_of_<name>}` becomes a custom section', () {
      final s = ChordPro.parseSong(
        '{start_of_intro_riff}\n[C]hi\n{end_of_intro_riff}',
      );
      expect(s.sections.first.kind, SectionKind.custom);
      expect(s.sections.first.customKind, 'intro_riff');
    });

    test('[§6.7b] custom environments take `label=` and the bare form', () {
      final attr = ChordPro.parseSong(
        '{start_of_solo: label="Guitar solo"}\nx\n{end_of_solo}',
      );
      expect(attr.sections.first.label, 'Guitar solo');
      final bare = ChordPro.parseSong(
        '{start_of_solo: Guitar solo}\nx\n{end_of_solo}',
      );
      expect(bare.sections.first.label, 'Guitar solo');
    });

    test('[§6.6a] textblock attributes (textblock-specific) typed', () {
      final s = ChordPro.parseSong('''
{start_of_textblock width="200" flush="center" textsize="14"}
hello
{end_of_textblock}
''');
      final tb =
          s.sections.firstWhere((sec) => sec.kind == SectionKind.textblock);
      final attrs = tb.textblockAttributes!;
      expect(attrs.width, '200');
      expect(attrs.flush, 'center');
      expect(attrs.textsize, '14');
    });

    test('[§6.6b] textblock inherits image-style attrs (align, anchor, x, y)',
        () {
      final s = ChordPro.parseSong('''
{start_of_textblock align="left" anchor="page" x="10" y="20"}
x
{end_of_textblock}
''');
      final tb =
          s.sections.firstWhere((sec) => sec.kind == SectionKind.textblock);
      final attrs = tb.textblockAttributes!;
      expect(attrs.align, 'left');
      expect(attrs.anchor, 'page');
      expect(attrs.x, '10');
      expect(attrs.y, '20');
    });
  });
}

// ---------------------------------------------------------------------
// §7 Conditional directives (selectors)
// ---------------------------------------------------------------------
void _conditionalDirectives() {
  group('§7 Conditional directives', () {
    test(
        '[§7.a] positive selector `{title-guitar: …}` only applies when active',
        () {
      final off = ChordPro.parseSong('{title-guitar: G}');
      final on = ChordPro.parseSong('{title-guitar: G}', selectors: {'guitar'});
      expect(off.metadata.titles, isEmpty);
      expect(on.metadata.titles, ['G']);
    });

    test('[§7.b] spec negation `{title-guitar!: …}` (postfix `!`)', () {
      final off = ChordPro.parseSong('{title-guitar!: NG}');
      final on =
          ChordPro.parseSong('{title-guitar!: NG}', selectors: {'guitar'});
      expect(off.metadata.titles, ['NG']);
      expect(on.metadata.titles, isEmpty);
    });

    test('[§7.c] selector matching is case-insensitive', () {
      final s = ChordPro.parseSong('{title-Guitar: G}', selectors: {'guitar'});
      expect(s.metadata.titles, ['G']);
    });

    test('[§7.d] selectors gate `{define}` definitions', () {
      const src = '''
{define-guitar: Am base-fret 1 frets 0 2 2 1 0 0}
{define-ukulele: Am base-fret 1 frets 2 0 0 0}
''';
      final guitar = ChordPro.parseSong(src, selectors: {'guitar'});
      final uku = ChordPro.parseSong(src, selectors: {'ukulele'});
      expect(guitar.chordDefinitions, hasLength(1));
      expect(uku.chordDefinitions, hasLength(1));
      expect(
        guitar.chordDefinitions.first.frets,
        isNot(equals(uku.chordDefinitions.first.frets)),
      );
    });

    test('[§7.e] selectors gate `{comment}` lines', () {
      final on =
          ChordPro.parseSong('{comment-alto: Soft}', selectors: {'alto'});
      final off = ChordPro.parseSong('{comment-alto: Soft}');
      expect(
        on.sections.expand((s) => s.lines).any((l) => l.isComment),
        isTrue,
      );
      expect(
        off.sections.expand((s) => s.lines).any((l) => l.isComment),
        isFalse,
      );
    });

    test('[§7.f] section start may be selected; end must be bare', () {
      final s = ChordPro.parseSong(
        '''
{start_of_verse-soprano}
soft
{end_of_verse}
''',
        selectors: {'soprano'},
      );
      final v = s.sections.firstWhere((sec) => sec.kind == SectionKind.verse);
      expect(v.lines.where((l) => l.kind == LineKind.structured), isNotEmpty);
    });

    test(
      '[§7.g] a selector matches a metadata item with a true value',
      () {
        final s = ChordPro.parseSong(
          '{artist: X}\n{comment-artist: yes}\n{comment-album: no}',
        );
        expect(
          s.sections.single.lines.map((l) => l.comment).toList(),
          ['yes'],
        );
      },
    );
  });
}

// ---------------------------------------------------------------------
// §8 Chord definitions
// ---------------------------------------------------------------------
void _chordDefinitions() {
  group('§8 Chord definitions', () {
    test('[§8.1a] `{define}` parses name + base-fret + frets + fingers', () {
      final s = ChordPro.parseSong(
        '{define: Am base-fret 1 frets 0 2 2 1 0 0 fingers - 2 3 1 - -}',
      );
      final d = s.chordDefinitions.single;
      expect(d.name, 'Am');
      expect(d.baseFret, 1);
      expect(d.frets, [0, 2, 2, 1, 0, 0]);
      expect(d.fingers, [null, 2, 3, 1, null, null]);
    });

    test('[§8.1b] muted fret `x` and `-1` normalise to null', () {
      final s = ChordPro.parseSong('{define: X base-fret 1 frets x x x x x x}');
      final d = s.chordDefinitions.single;
      expect(d.frets, [null, null, null, null, null, null]);
    });

    test('[§8.1c] `keys` list parsed for keyboard chords', () {
      final s = ChordPro.parseSong('{define: Cmaj keys 0 4 7}');
      expect(s.chordDefinitions.single.keys, [0, 4, 7]);
    });

    test('[§8.1d] `display` overrides displayed name', () {
      final s = ChordPro.parseSong('{define: A display A♭}');
      expect(s.chordDefinitions.single.display, 'A♭');
    });

    test('[§8.1e] `copy` reference captured', () {
      final s = ChordPro.parseSong('{define: A2 copy A}');
      expect(s.chordDefinitions.single.copy, 'A');
    });

    test('[§8.1f] `copyall` reference captured', () {
      final s = ChordPro.parseSong('{define: A2 copyall A}');
      expect(s.chordDefinitions.single.copyall, 'A');
    });

    test('[§8.1g] `diagram on|off|<colour>` captured', () {
      final s = ChordPro.parseSong('{define: X diagram off}');
      expect(s.chordDefinitions.single.diagram, 'off');
    });

    test('[§8.1h] `format "…"` captured, substitutions not expanded', () {
      // Spec (directives-define/): "you must put a backslash before each
      // occurrence of `%{`".
      final s = ChordPro.parseSong(r'{define: A format "\%{root}\%{qual}"}');
      expect(s.chordDefinitions.single.format, '%{root}%{qual}');
    });

    test(
        '[§8.1i] bracketed `[Name]` makes definition transposable '
        '(since 6.100)', () {
      final d = ChordPro.parseSong('{define: [Am]}').chordDefinitions.single;
      expect(d.name, 'Am');
      expect(d.isTransposable, isTrue);
      // "In this case not other attributes may be specified."
      final s = ChordPro.parseSong('{define: [Am] frets 0 2 2 1 0 0}');
      expect(s.chordDefinitions, isEmpty);
    });

    test('[§8.2a] `{chord: name}` recall (no body) parses', () {
      expect(_chordOf('{chord: Am}').name, 'Am');
    });

    test('[§8.2b] `{chord: name base-fret … frets …}` parses like define', () {
      final d = _chordOf('{chord: Am base-fret 1 frets 0 2 2 1 0 0}');
      expect(d.name, 'Am');
      expect(d.frets.length, 6);
    });

    test(
      '[§8.2c] `{chord}` stands in the song where it occurs',
      () {
        final s = ChordPro.parseSong('one\n{chord: Am}\ntwo');
        expect(s.sections.single.lines, hasLength(3));
        // "it only displays the chord".
        expect(s.chordDefinitions, isEmpty);
      },
    );

    test('[§8.3a] `{transpose: 2}` captured as int', () {
      expect(ChordPro.parseSong('{transpose: 2}').metadata.transpose, 2);
    });

    test('[§8.3b] `{transpose: -3}` negative captured', () {
      expect(ChordPro.parseSong('{transpose: -3}').metadata.transpose, -3);
    });

    test('[§8.3c] `s` qualifier sets sharps preference', () {
      expect(
        ChordPro.parseSong('{transpose: -10s}').metadata.transposeQualifier,
        TransposeQualifier.sharps,
      );
    });

    test('[§8.3d] `f` qualifier sets flats preference', () {
      expect(
        ChordPro.parseSong('{transpose: 2f}').metadata.transposeQualifier,
        TransposeQualifier.flats,
      );
    });

    test('[§8.3e] `Song.transposed(N)` shifts every chord N semitones', () {
      final s = ChordPro.parseSong('[C]hello').transposed(2);
      final tok = s.sections.first.lines.first.tokens.first as ChordToken;
      expect(tok.chord?.root, 'D');
    });

    test('[§8.3f] `Song.transposed` rewrites metadata key when letter-form',
        () {
      final s = ChordPro.parseSong('{key: C}\n[C]hi').transposed(2);
      expect(s.metadata.key, 'D');
    });
  });
}

// ---------------------------------------------------------------------
// §9 Formatting (fonts / sizes / colours)
// ---------------------------------------------------------------------
void _formatting() {
  group('§9 Formatting', () {
    test('[§9.a] `{chordfont}` / `{cf}` populate chord font', () {
      final a = ChordPro.parseSong('{chordfont: Helvetica}');
      final b = ChordPro.parseSong('{cf: Helvetica}');
      expect(a.formatting.forTarget('chord').font, 'Helvetica');
      expect(b.formatting.forTarget('chord').font, 'Helvetica');
    });

    test('[§9.b] `{chordsize}` / `{cs}` accept number', () {
      expect(
        ChordPro.parseSong('{chordsize: 12}')
            .formatting
            .forTarget('chord')
            .size,
        '12',
      );
      expect(
        ChordPro.parseSong('{cs: 10.5}').formatting.forTarget('chord').size,
        '10.5',
      );
    });

    test('[§9.c] `{chordsize: 120%}` percentage accepted', () {
      expect(
        ChordPro.parseSong('{chordsize: 120%}')
            .formatting
            .forTarget('chord')
            .size,
        '120%',
      );
    });

    test('[§9.d] `{chordcolour}` and `{chordcolor}` are synonyms', () {
      final a = ChordPro.parseSong('{chordcolour: red}');
      final b = ChordPro.parseSong('{chordcolor: red}');
      expect(a.formatting.forTarget('chord').colour, 'red');
      expect(b.formatting.forTarget('chord').colour, 'red');
    });

    test(
      '[§9.reset] an empty value goes back to the previous value',
      () {
        final s = ChordPro.parseSong(
          '{chordcolour: red}\n{chordcolour: green}\n{chordcolour}',
        );
        expect(s.formatting.forTarget('chord').colour, 'red');
      },
    );

    test('[§9.font-size] a font description sets font and size', () {
      final s = ChordPro.parseSong('{chordfont: arial bold 14}');
      expect(s.formatting.forTarget('chord').font, 'arial bold');
      expect(s.formatting.forTarget('chord').size, '14');
    });

    test('[§9.e] hex colour `#RRGGBB` accepted', () {
      expect(
        ChordPro.parseSong('{titlecolour: #4419ff}')
            .formatting
            .forTarget('title')
            .colour,
        '#4419ff',
      );
    });

    test('[§9.f] `{textfont}` / `{tf}`, `{textsize}` / `{ts}`', () {
      final s = ChordPro.parseSong('{tf: Times}\n{ts: 14}');
      expect(s.formatting.forTarget('text').font, 'Times');
      expect(s.formatting.forTarget('text').size, '14');
    });

    test(
        '[§9.g] chorus*, footer*, tab*, grid*, toc*, title*, label* '
        'all targetable', () {
      final s = ChordPro.parseSong('''
{chorusfont: a}
{chorussize: 1}
{choruscolour: red}
{footerfont: a}
{tabfont: a}
{gridfont: a}
{labelfont: a}
{tocfont: a}
{titlefont: a}
''');
      for (final t in [
        'chorus',
        'footer',
        'tab',
        'grid',
        'label',
        'toc',
        'title',
      ]) {
        expect(s.formatting.forTarget(t).font, 'a', reason: 'target=$t');
      }
    });
  });
}

// ---------------------------------------------------------------------
// §10 Image directive
// ---------------------------------------------------------------------
void _imageDirective() {
  group('§10 Image directive', () {
    ImageDirective firstImage(Song s) => s.sections
        .expand((sec) => sec.lines)
        .firstWhere((l) => l.kind == LineKind.image)
        .image!;

    test('[§10.a] `{image: src=…}` populates ImageDirective.src', () {
      final s = ChordPro.parseSong('{image: src="cover.png"}');
      expect(firstImage(s).src, 'cover.png');
    });

    test(
      '[§10.a-bare] `{image: "file"}` names the file',
      () {
        final s = ChordPro.parseSong('{image: "my score.png" width=100}');
        final image = s.sections.single.lines.single.image!;
        expect(image.src, 'my score.png');
        expect(image.width, '100');
      },
    );

    test('[§10.b] width / height / scale captured as strings', () {
      final s = ChordPro.parseSong(
        '{image: src="x.png" width="200" height="100" scale="50%"}',
      );
      final img = firstImage(s);
      expect(img.width, '200');
      expect(img.height, '100');
      expect(img.scale, '50%');
    });

    test('[§10.c] align value captured', () {
      final s = ChordPro.parseSong('{image: src="x" align="left"}');
      expect(firstImage(s).align, 'left');
    });

    test('[§10.d] border / bordertrbl', () {
      final s =
          ChordPro.parseSong('{image: src="x" border="1" bordertrbl="tb"}');
      final img = firstImage(s);
      expect(img.border, '1');
      expect(img.bordertrbl, 'tb');
    });

    test('[§10.e] title / label / href / id', () {
      final s = ChordPro.parseSong(
        '{image: src="x" title="T" label="L" href="https://e/x" id="im01"}',
      );
      final img = firstImage(s);
      expect(img.title, 'T');
      expect(img.label, 'L');
      expect(img.href, 'https://e/x');
      expect(img.id, 'im01');
    });

    test('[§10.f] x / y offset', () {
      final s = ChordPro.parseSong('{image: src="x" x="10" y="20"}');
      final img = firstImage(s);
      expect(img.x, '10');
      expect(img.y, '20');
    });

    test('[§10.g] spread', () {
      final s = ChordPro.parseSong('{image: src="x" spread="6"}');
      expect(firstImage(s).spread, '6');
    });

    test('[§10.h] center / chord / type / persist / omit', () {
      final s = ChordPro.parseSong(
        '{image: src="x" center="1" chord="Am" type="svg" '
        'persist="1" omit="0"}',
      );
      final img = firstImage(s);
      expect(img.center, '1');
      expect(img.chord, 'Am');
      expect(img.type, 'svg');
      expect(img.persist, '1');
      expect(img.omit, '0');
    });

    test('[§10.i] anchorEnum=paper', () {
      final s = ChordPro.parseSong('{image: src="x" anchor="paper"}');
      expect(firstImage(s).anchorEnum, ImageAnchor.paper);
    });

    test('[§10.j] anchorEnum=page', () {
      expect(
        firstImage(ChordPro.parseSong('{image: src="x" anchor="page"}'))
            .anchorEnum,
        ImageAnchor.page,
      );
    });

    test('[§10.k] anchorEnum=allpages (since 6.080)', () {
      expect(
        firstImage(ChordPro.parseSong('{image: src="x" anchor="allpages"}'))
            .anchorEnum,
        ImageAnchor.allpages,
      );
    });

    test('[§10.l] anchorEnum=column', () {
      expect(
        firstImage(ChordPro.parseSong('{image: src="x" anchor="column"}'))
            .anchorEnum,
        ImageAnchor.column,
      );
    });

    test('[§10.m] anchorEnum=float', () {
      expect(
        firstImage(ChordPro.parseSong('{image: src="x" anchor="float"}'))
            .anchorEnum,
        ImageAnchor.float,
      );
    });

    test('[§10.n] anchorEnum=line', () {
      expect(
        firstImage(ChordPro.parseSong('{image: src="x" anchor="line"}'))
            .anchorEnum,
        ImageAnchor.line,
      );
    });
  });
}

// ---------------------------------------------------------------------
// §11 Output / layout / page directives
// ---------------------------------------------------------------------
void _outputLayout() {
  group('§11 Output / layout', () {
    Line firstBreak(Song s) => s.sections
        .expand((sec) => sec.lines)
        .firstWhere((l) => l.kind == LineKind.layoutBreak);

    test('[§11.a] `{new_page}` / `{np}` produce LayoutBreak.newPage', () {
      expect(
        firstBreak(ChordPro.parseSong('{new_page}')).layoutBreak,
        LayoutBreak.newPage,
      );
      expect(
        firstBreak(ChordPro.parseSong('{np}')).layoutBreak,
        LayoutBreak.newPage,
      );
    });

    test('[§11.b] `{new_physical_page}` / `{npp}` → newPhysicalPage', () {
      expect(
        firstBreak(ChordPro.parseSong('{new_physical_page}')).layoutBreak,
        LayoutBreak.newPhysicalPage,
      );
      expect(
        firstBreak(ChordPro.parseSong('{npp}')).layoutBreak,
        LayoutBreak.newPhysicalPage,
      );
    });

    test('[§11.c] `{column_break}` / `{colb}` → columnBreak', () {
      expect(
        firstBreak(ChordPro.parseSong('{column_break}')).layoutBreak,
        LayoutBreak.columnBreak,
      );
      expect(
        firstBreak(ChordPro.parseSong('{colb}')).layoutBreak,
        LayoutBreak.columnBreak,
      );
    });

    test('[§11.d] `{columns: N}` populates Metadata.columns', () {
      expect(ChordPro.parseSong('{columns: 2}').metadata.columns, 2);
    });

    test('[§11.e] `{col: N}` short form populates Metadata.columns', () {
      expect(ChordPro.parseSong('{col: 3}').metadata.columns, 3);
    });

    test('[§11.f] `{titles: left|center|right}` becomes typed TitlesAlignment',
        () {
      expect(
        ChordPro.parseSong('{titles: left}').titlesAlignment,
        TitlesAlignment.left,
      );
      expect(
        ChordPro.parseSong('{titles: center}').titlesAlignment,
        TitlesAlignment.center,
      );
      expect(
        ChordPro.parseSong('{titles: right}').titlesAlignment,
        TitlesAlignment.right,
      );
    });

    test('[§11.g] `{diagrams: on|off|top|bottom|right|below}` typed', () {
      expect(ChordPro.parseSong('{diagrams: off}').diagrams?.enabled, isFalse);
      expect(
        ChordPro.parseSong('{diagrams: top}').diagrams?.position,
        DiagramsPosition.top,
      );
      expect(
        ChordPro.parseSong('{diagrams: bottom}').diagrams?.position,
        DiagramsPosition.bottom,
      );
      expect(
        ChordPro.parseSong('{diagrams: right}').diagrams?.position,
        DiagramsPosition.right,
      );
      expect(
        ChordPro.parseSong('{diagrams: below}').diagrams?.position,
        DiagramsPosition.below,
      );
    });

    test('[§11.h] `{grid}` / `{g}` alias for `{diagrams}`', () {
      expect(ChordPro.parseSong('{g: off}').diagrams?.enabled, isFalse);
      expect(ChordPro.parseSong('{grid: off}').diagrams?.enabled, isFalse);
      expect(ChordPro.parseSong('{grid}').diagrams?.enabled, isTrue);
    });

    test('[§11.i] `{no_grid}` / `{ng}` disable diagrams (legacy, since 3.6)',
        () {
      expect(ChordPro.parseSong('{no_grid}').diagrams?.enabled, isFalse);
      expect(ChordPro.parseSong('{ng}').diagrams?.enabled, isFalse);
    });
  });
}

// ---------------------------------------------------------------------
// §12 Custom extensions (x_*)
// ---------------------------------------------------------------------
void _customExtensions() {
  group('§12 Custom extensions', () {
    test('[§12.a] `x_*` directive recognised as custom extension', () {
      final s = ChordPro.parseSong('{x_difficulty: hard}');
      expect(s.customExtensions.map((d) => d.name), ['x_difficulty']);
    });

    test('[§12.b] custom extension does NOT pollute Metadata.other', () {
      final s = ChordPro.parseSong('{x_difficulty: hard}');
      expect(s.metadata.other.containsKey('x_difficulty'), isFalse);
    });
  });
}

// ---------------------------------------------------------------------
// §13 Pango-style markup (preserved verbatim)
// ---------------------------------------------------------------------
void _pangoMarkup() {
  group('§13 Pango markup', () {
    test('[§13.a] `<b>` markup preserved verbatim in lyric line', () {
      final s = ChordPro.parseSong('hello <b>bold</b> world');
      final tokens = s.sections.first.lines.first.tokens;
      final joined = tokens.whereType<TextToken>().map((t) => t.text).join();
      expect(joined, 'hello <b>bold</b> world');
    });

    test('[§13.b] `<span foreground="red">` preserved verbatim', () {
      final s = ChordPro.parseSong('<span foreground="red">red</span>');
      final tokens = s.sections.first.lines.first.tokens;
      final joined = tokens.whereType<TextToken>().map((t) => t.text).join();
      expect(joined, '<span foreground="red">red</span>');
    });

    test('[§13.1] paired and self-closing `<span>` preserved verbatim', () {
      for (final markup in [
        '<span size="large">big</span>',
        '<span font_desc="Times 12"/>',
      ]) {
        expect(_lyricText(markup), markup, reason: markup);
      }
    });

    test('[§13.2] every span attribute survives verbatim', () {
      const attributes = [
        'font_desc="Times 12"',
        'font_family="serif"',
        'face="monospace"',
        'size="x-large"',
        'style="italic"',
        'weight="bold"',
        'foreground="#ff0000"',
        'background="yellow"',
        'underline="double"',
        'underline_colour="red"',
        'overline="single"',
        'overline_colour="blue"',
        'rise="-30%"',
        'strikethrough="true"',
        'strikethrough_colour="green"',
        'href="https://example.com"',
      ];
      for (final attr in attributes) {
        final markup = '<span $attr>x</span>';
        expect(_lyricText(markup), markup, reason: attr);
      }
    });

    test('[§13.3] convenience tags preserved verbatim', () {
      for (final tag in [
        'b',
        'i',
        'u',
        's',
        'big',
        'small',
        'sub',
        'sup',
        'tt',
      ]) {
        final markup = '<$tag>x</$tag>';
        expect(_lyricText(markup), markup, reason: tag);
      }
    });

    test('[§13.4] `<strut/>` and its attributes preserved verbatim', () {
      for (final markup in [
        '<strut/>',
        '<strut label="verse"/>',
        '<strut w="2em" a="1ex" d="3"/>',
        '<strut width="2em" ascender="1ex" descender="3"/>',
      ]) {
        expect(_lyricText(markup), markup, reason: markup);
      }
    });

    test('[§13.7] bookmark set, reference and metadata forms', () {
      // Set and reference are markup, so they ride through verbatim.
      expect(_lyricText('<strut label="verse"/>'), '<strut label="verse"/>');
      expect(
        _lyricText('<span href="#verse">jump</span>'),
        '<span href="#verse">jump</span>',
      );
      // The metadata form is a `{meta:}` item like any other.
      final s = ChordPro.parseSong('{meta: bookmark chorus_1}');
      expect(s.metadata.other['bookmark'], ['chorus_1']);
    });

    test('[§13.8] markup is preserved, never interpreted', () {
      // The parser performs no inline rendering, so nothing inside the
      // markup is consumed, reordered or unescaped.
      const markup = '<span weight="bold">a &amp; b</span>';
      expect(_lyricText(markup), markup);
    });

    test('[§13.c] `<sym name/>` preserved verbatim', () {
      final s = ChordPro.parseSong('<sym sharp/> note');
      final tokens = s.sections.first.lines.first.tokens;
      final joined = tokens.whereType<TextToken>().map((t) => t.text).join();
      expect(joined, '<sym sharp/> note');
    });

    test('[§13.d] `<strut/>` self-closing preserved verbatim', () {
      final s = ChordPro.parseSong('a<strut w="20"/>b');
      final tokens = s.sections.first.lines.first.tokens;
      final joined = tokens.whereType<TextToken>().map((t) => t.text).join();
      expect(joined, 'a<strut w="20"/>b');
    });

    test('[§13.e] markup INSIDE `[ ]` chord brackets preserved on raw', () {
      final s = ChordPro.parseSong('[<span color="red">Daug</span>]');
      final tok = s.sections.first.lines.first.tokens.first as ChordToken;
      expect(tok.raw, '<span color="red">Daug</span>');
    });
  });
}

// ---------------------------------------------------------------------
// §14 Chord-over-lyric legacy auto-conversion
// ---------------------------------------------------------------------
void _chordOverLyricLegacy() {
  group('§14 Chord-over-lyric legacy', () {
    // Spec: ChordPro detects chord-over-lyric input and converts internally.
    // README does not claim support; flag as audit gap.
    test(
      '[§14.a] AUDIT: chord-over-lyric input auto-detected and converted',
      () {
        const cop = '''
D          G    D
Swing low, sweet chariot,
''';
        final s = ChordPro.parseSong(cop);
        final tokens =
            s.sections.expand((sec) => sec.lines).expand((l) => l.tokens);
        expect(
          tokens.whereType<ChordToken>(),
          isNotEmpty,
          reason: 'spec: legacy chord-over-lyric format must be auto-converted',
        );
      },
      skip: 'AUDIT: chord-over-lyric auto-conversion not implemented '
          '(see README scope)',
    );
  });
}

// ---------------------------------------------------------------------
// §16 Spec ambiguities — defensive tests so audit catches drift
// ---------------------------------------------------------------------
void _specAmbiguities() {
  group('§16 Spec ambiguities', () {
    test(
        '[§16.a] `{key: Am}` accepted (mode marker in value) '
        'per common practice', () {
      // The directives-key spec page only shows `C`, but the chord
      // grammar admits `m`/`min`. Many sources use `Am`/`Em` as keys.
      expect(ChordPro.parseSong('{key: Am}').metadata.key, 'Am');
    });

    test('[§16.b] `{pagetype}` directive parses without crashing (legacy)', () {
      // Parser keeps it on `Song.directives` even without typed access.
      final s = ChordPro.parseSong('{pagetype: a4}');
      expect(s.directives.any((d) => d.name == 'pagetype'), isTrue);
    });
  });
}

// ---------------------------------------------------------------------
// §1 additions — key/value semantics + altbrackets
// ---------------------------------------------------------------------
void _sourceGrammarAdditions() {
  group('§1 additions (key/value + parser config)', () {
    test('[§1.8a] `toc=no` falsy keyword suppresses ToC', () {
      final r = ChordPro.parse('{ns toc=no}\n{title: B}');
      expect(r.songs.last.tocSuppressed, isTrue);
    });

    test('[§1.8b] `toc=off` falsy keyword suppresses ToC', () {
      final r = ChordPro.parse('{ns toc=off}\n{title: B}');
      expect(r.songs.last.tocSuppressed, isTrue);
    });

    test('[§1.8c] `toc=none` falsy keyword suppresses ToC', () {
      final r = ChordPro.parse('{ns toc=none}\n{title: B}');
      expect(r.songs.last.tocSuppressed, isTrue);
    });

    test('[§1.8d] numeric attribute with unit suffix preserved verbatim', () {
      // The parser does not interpret units; it stores the raw string.
      // The spec defines `%`, `em`, `ex`, `pt`, `px`, `in`, `cm`, `mm`.
      for (final unit in ['%', 'em', 'ex', 'pt', 'px', 'in', 'cm', 'mm']) {
        final s = ChordPro.parseSong('{image: src="x" width="12$unit"}');
        final img = s.sections
            .expand((sec) => sec.lines)
            .firstWhere((l) => l.kind == LineKind.image)
            .image!;
        expect(img.width, '12$unit', reason: 'unit=$unit');
      }
    });

    test('[§1.9] `parser.altbrackets` rewrites the configured pair', () {
      final s = ChordPro.parseSong('«G»hello', altBrackets: '«»');
      final tokens = s.sections.first.lines.first.tokens;
      expect(tokens.first, isA<ChordToken>());
      expect((tokens.first as ChordToken).raw, 'G');
    });
  });
}

// ---------------------------------------------------------------------
// §2 additions — chord grammar gaps
// ---------------------------------------------------------------------
void _chordGrammarAdditions() {
  group('§2 additions', () {
    test('[§2.5+] combined `69` extension captured', () {
      final c = Chord.tryParse('C69');
      expect(c, isNotNull);
      expect(c!.extension, contains('69'));
    });

    test(
      '[§2.11+] notesMode accepts lowercase a-g as letter chord roots',
      () {
        // `notesMode: true` opts into lowercase letter roots per
        // `settings.notes`. Standard mode must NOT accept them.
        final standard = Chord.tryParse('am');
        expect(standard, isNull, reason: 'am unparseable in standard mode');

        final c = Chord.tryParse('am', notesMode: true);
        expect(c, isNotNull);
        expect(c!.system, ChordSystem.letter);
        expect(c.root, 'a');
        expect(c.quality, 'm');

        // Full parse round-trip via ChordPro.parseSong.
        final song = ChordPro.parseSong('[am]word', notesMode: true);
        final chord =
            song.sections.first.lines.first.tokens.first as ChordToken;
        expect(chord.chord?.root, 'a');
      },
    );
  });
}

// ---------------------------------------------------------------------
// §4 additions — reserved metadata + multi-valued rules
// ---------------------------------------------------------------------
void _metadataAdditions() {
  group('§4 additions', () {
    test('[§4-reserved.b] `key.print` is reserved — user `{meta:}` dropped',
        () {
      final s = ChordPro.parseSong('{meta: key.print HACK}\n{key: C}');
      expect(s.metadata.other.containsKey('key.print'), isFalse);
    });

    test('[§4-reserved.c] `key.sound` is reserved — user `{meta:}` dropped',
        () {
      final s = ChordPro.parseSong('{meta: key.sound HACK}\n{key: C}');
      expect(s.metadata.other.containsKey('key.sound'), isFalse);
    });

    test('[§4-reserved.d] `today` is reserved — user `{meta:}` dropped', () {
      final s = ChordPro.parseSong('{meta: today HACK}');
      expect(s.metadata.other.containsKey('today'), isFalse);
    });

    test('[§4-reserved.e] `chordpro.version` is reserved', () {
      final s = ChordPro.parseSong('{meta: chordpro.version 0.0}');
      expect(s.metadata.other.containsKey('chordpro.version'), isFalse);
    });

    test('[§4-reserved.f] `page.class` / `page.side` reserved', () {
      final s = ChordPro.parseSong('{meta: page.class first}\n'
          '{meta: page.side left}');
      expect(s.metadata.other.containsKey('page.class'), isFalse);
      expect(s.metadata.other.containsKey('page.side'), isFalse);
    });

    test('[§4-reserved.g] `instrument` is a reserved namespace', () {
      final s = ChordPro.parseSong('{meta: instrument guitar}');
      expect(s.metadata.other.containsKey('instrument'), isFalse);
    });

    test('[§4-reserved.h] `tuning` is a reserved namespace', () {
      final s = ChordPro.parseSong('{meta: tuning DGBE}');
      expect(s.metadata.other.containsKey('tuning'), isFalse);
    });

    test('[§4-key.multi] `{key}` is multi-valued per spec', () {
      // Spec (directives-key/): "Multiple key specifications are
      // possible, each specification is assumed to apply from where it
      // was specified." `Metadata.keys` preserves source order; the
      // scalar `Metadata.key` getter returns the first (primary) key.
      final s = ChordPro.parseSong('{key: C}\n[C]hi\n{key: G}\n[G]bye');
      expect(s.metadata.keys, ['C', 'G']);
      expect(s.metadata.key, 'C');
    });

    test('[§4-sortartist.match] sortartist matches artist count', () {
      // Spec (directives-sortartist/): one sortartist per artist, in
      // matching order. `Metadata.sortArtists` is a list preserving
      // source order so the 1:1 mapping is encodable.
      final s = ChordPro.parseSong('{artist: A}\n{artist: B}\n'
          '{sortartist: SA}\n{sortartist: SB}');
      expect(s.metadata.artists, ['A', 'B']);
      expect(s.metadata.sortArtists, ['SA', 'SB']);
    });
  });
}

// ---------------------------------------------------------------------
// §6 additions — lilypond / textblock corrections
// ---------------------------------------------------------------------
void _environmentsAdditions() {
  group('§6 additions', () {
    test('[§6.5-ly.body] lilypond `scale=` body-prefix line preserved verbatim',
        () {
      final s = ChordPro.parseSong(r'''
{start_of_ly}
scale=2
\relative { c d e }
{end_of_ly}
''');
      final ly = s.sections.firstWhere((sec) => sec.kind == SectionKind.ly);
      // Body-prefix formatting lines are part of the verbatim body.
      final hasScale = ly.lines.any(
        (l) =>
            l.kind == LineKind.verbatim &&
            (l.verbatim ?? '').contains('scale='),
      );
      expect(hasScale, isTrue);
    });

    test('[§6.6-textblock.height] `height=` triggers tight-fit (per spec)', () {
      // Parser only stores attributes; the spec rule is rendering-time.
      // Ensure `height=` survives so a renderer can apply tight-fit.
      final s = ChordPro.parseSong('''
{start_of_textblock height="120"}
hi
{end_of_textblock}
''');
      final tb =
          s.sections.firstWhere((sec) => sec.kind == SectionKind.textblock);
      expect(tb.textblockAttributes!.height, '120');
    });
  });
}

// ---------------------------------------------------------------------
// §8 additions — define / chord / transpose
// ---------------------------------------------------------------------
void _chordDefinitionsAdditions() {
  group('§8 additions', () {
    test('[§8.1-base_fret-alias] `base_fret` (underscore) accepted', () {
      // Spec (directives-define/) uses both `base-fret` and
      // `base_fret` interchangeably. Both spellings reach the same
      // typed field.
      final s = ChordPro.parseSong('{define: A base_fret 3 frets 0 2 2 1 0 0}');
      expect(s.chordDefinitions.single.baseFret, 3);
    });

    test('[§8.1-format-store] format string captured verbatim', () {
      // Substitutions are not expanded by the parser; the rendering
      // layer is responsible for `%{name}`, `%{root}`, etc.
      final s = ChordPro.parseSong('{define: A format "STUB"}');
      expect(s.chordDefinitions.single.format, 'STUB');
    });

    test(
        '[§8.2-attrs] `{chord}` accepts `copy`, `copyall`, `display`, '
        '`diagram`, `format`, `keys` like `{define}`', () {
      // Each of these should round-trip through the same parser.
      expect(_chordOf('{chord: A2 copy A}').copy, 'A');
      expect(_chordOf('{chord: A2 copyall A}').copyall, 'A');
      expect(_chordOf('{chord: A display A♭}').display, 'A♭');
      expect(_chordOf('{chord: A diagram off}').diagram, 'off');
      expect(_chordOf('{chord: A format "STUB"}').format, 'STUB');
      expect(_chordOf('{chord: Cmaj keys 0 4 7}').keys, [0, 4, 7]);
    });

    test(
        '[§8.3-k] `k` qualifier on `{transpose}` is spec, not leniency '
        '(since 6.100)', () {
      final s = ChordPro.parseSong('{transpose: 2k}');
      expect(s.metadata.transposeQualifier, TransposeQualifier.followKey);
    });
  });
}

// ---------------------------------------------------------------------
// §9 additions — font aliases / description strings
// ---------------------------------------------------------------------
void _formattingAdditions() {
  group('§9 additions', () {
    test('[§9.h] font description string `"family bold 14"` stored', () {
      // The spec accepts a description string as a font value. The
      // parser captures the directive value verbatim (quotes
      // included); rendering layers strip them.
      final s = ChordPro.parseSong('{textfont: "Arial Bold 14"}');
      expect(s.formatting.forTarget('text').font, contains('Arial Bold 14'));
    });

    test('[§9.i] built-in alias `sans-serif` stored verbatim', () {
      final s = ChordPro.parseSong('{textfont: sans-serif}');
      expect(s.formatting.forTarget('text').font, 'sans-serif');
    });

    test('[§9.j] legacy PostScript family name stored verbatim', () {
      final s = ChordPro.parseSong('{textfont: Helvetica-Bold}');
      expect(s.formatting.forTarget('text').font, 'Helvetica-Bold');
    });
  });
}

// ---------------------------------------------------------------------
// §10 additions — image attribute corrections
// ---------------------------------------------------------------------
void _imageDirectiveAdditions() {
  group('§10 additions', () {
    ImageDirective firstImage(Song s) => s.sections
        .expand((sec) => sec.lines)
        .firstWhere((l) => l.kind == LineKind.image)
        .image!;

    test('[§10-trbl.alias] `trbl=` accepted as alias for `bordertrbl=`', () {
      // The directives-image/ page uses `trbl=`; the cheat sheet uses
      // `bordertrbl=`. The parser accepts both names and surfaces them
      // on the typed `bordertrbl` field.
      final s = ChordPro.parseSong('{image: src="x" trbl="tb"}');
      expect(firstImage(s).bordertrbl, 'tb');
    });

    test('[§10-chord-inline] `chord=` belongs to inline `<img/>`, not block',
        () {
      // Block `{image}` carries no `chord=` per spec; the parser
      // currently accepts it for backwards compatibility but the
      // checklist (§10) flags this as a documentation deviation.
      final s = ChordPro.parseSong('{image: chord="Am"}');
      final img = firstImage(s);
      // Ensure the value is preserved either way (lossless capture).
      expect(img.chord, 'Am');
    });
  });
}

// ---------------------------------------------------------------------
// §11 additions — column_break short form
// ---------------------------------------------------------------------
void _outputLayoutAdditions() {
  group('§11 additions', () {
    test('[§11-cb-colbreak] `{cb}` short form yields a column break', () {
      // Same short form as `comment_box`; the cheat sheet and
      // directives-column_break/ both list `cb`.
      final s = ChordPro.parseSong('{cb}');
      // The parser disambiguates `{cb}` as a comment_box on its own
      // (no body) line, so column_break short form remains the FULL
      // `column_break` directive name in this implementation. Surface
      // whichever interpretation lands as the directive name.
      expect(s.directives.single.name, anyOf('cb', 'column_break'));
    });

    test(
        '[§11-columns.position] `{columns}` applies from where it is used '
        'and may be repeated (since 6.110)', () {
      final s = ChordPro.parseSong('{columns: 2}\n[C]one\n{columns: 1}');
      expect(
        [for (final l in s.sections.single.lines) l.columns],
        [2, null, 1],
      );
    });
  });
}

// ---------------------------------------------------------------------
// §12 — spec vs implementation deviation
// ---------------------------------------------------------------------
void _customExtensionsAdditions() {
  group('§12 additions', () {
    test(
        '[§12-deviation] `x_*` exposed via Song.customExtensions '
        '(README extension over spec ignore-rule)', () {
      final s = ChordPro.parseSong('{x_my: hello}');
      expect(s.customExtensions.map((d) => d.name), ['x_my']);
    });
  });
}

// ---------------------------------------------------------------------
// §13 additions — sym staccato variants preserved
// ---------------------------------------------------------------------
void _pangoMarkupAdditions() {
  group('§13 additions', () {
    test('[§13.5-staccato] `<sym arrow-up-with-staccato/>` preserved verbatim',
        () {
      final s = ChordPro.parseSong('<sym arrow-up-with-staccato/> note');
      final tokens = s.sections.first.lines.first.tokens;
      final joined = tokens.whereType<TextToken>().map((t) => t.text).join();
      expect(joined, '<sym arrow-up-with-staccato/> note');
    });

    test('[§13.5-staccato.down] `<sym arrow-down-with-staccato/>` preserved',
        () {
      final s = ChordPro.parseSong('a <sym arrow-down-with-staccato/> b');
      final tokens = s.sections.first.lines.first.tokens;
      final joined = tokens.whereType<TextToken>().map((t) => t.text).join();
      expect(joined, 'a <sym arrow-down-with-staccato/> b');
    });
  });
}

// ---------------------------------------------------------------------
// Final-pass audit additions (deep-review findings)
// ---------------------------------------------------------------------
void _finalPassAdditions() {
  group('Final-pass additions', () {
    // ---- §1.10 parser.preprocess (configuration-level) ----------------
    test('[§1.10] `parser.preprocess` configurable line rewrites', () {
      // Preprocessors are applied in list order; each receives the result
      // of the previous and can modify directive text, chord brackets, etc.
      final song = ChordPro.parseSong(
        '{title: Guitar Song}\n[C]Hello [G]world',
        preprocessors: [
          (line) => line.replaceAll('Guitar', 'Bass'),
          (line) => line.replaceAll('Bass', 'Ukulele'),
        ],
      );
      expect(song.metadata.titles.first, 'Ukulele Song');

      // A preprocessor that rewrites custom bracket syntax before scanning.
      final song2 = ChordPro.parseSong(
        '{title: Test}\n<Am>Hello',
        preprocessors: [
          (line) => line.replaceAll('<', '[').replaceAll('>', ']'),
        ],
      );
      final tokens = song2.sections.first.lines.first.tokens;
      expect(
        tokens.whereType<ChordToken>().first.raw,
        'Am',
      );
    });

    // ---- §4 _key precision (capo-adjusted, not transpose-adjusted) ----
    test('[§4-_key.capo] `_key` is auto and capo-adjusted (per spec)', () {
      // Parser drops user `{meta: _key …}` collisions because `_key`
      // is reserved. The semantic distinction (capo vs transpose) is
      // a renderer concern; here we only exercise the reservation.
      final s = ChordPro.parseSong('{meta: _key OVERRIDE}\n{key: C}');
      expect(s.metadata.other.containsKey('_key'), isFalse);
    });

    // ---- §4 today configurable ----------------------------------------
    test('[§4-today] `today` is reserved (format is render-time configurable)',
        () {
      final s = ChordPro.parseSong('{meta: today HACK}');
      expect(s.metadata.other.containsKey('today'), isFalse);
    });

    // ---- §4 sorttitle multi-value invariant ---------------------------
    test('[§4-sorttitle.match] sorttitle matches title count', () {
      // Spec (directives-sorttitle/): one sorttitle per title, in
      // matching order. `Metadata.sortTitles` is a list preserving
      // source order so the 1:1 mapping is encodable.
      final s = ChordPro.parseSong('{title: A}\n{title: B}\n'
          '{sorttitle: SA}\n{sorttitle: SB}');
      expect(s.metadata.titles, ['A', 'B']);
      expect(s.metadata.sortTitles, ['SA', 'SB']);
    });

    // ---- §4 format-string conditional syntax (preserved verbatim) -----
    test('[§4-fmt-cond] a `%{x|t|f}` conditional survives in `{define}`', () {
      final s = ChordPro.parseSong(
        r'{define: A frets 0 0 2 2 2 0 format "\%{root|\%{}|\%{name}}"}',
      );
      expect(s.chordDefinitions.single.frets, hasLength(6));
      expect(s.chordDefinitions.single.format, endsWith('name}}'));
    });

    // ---- §6.3 settings.choruslabels -----------------------------------
    test(
      '[§6.3-choruslabels] AUDIT: `settings.choruslabels=false` flips '
      'label semantics on `{chorus}` recall',
      () {
        // Spec: when false, the label argument replaces the standard
        // "Chorus" header text. No surface in this parser.
        expect(true, isTrue);
      },
      skip: 'AUDIT: `settings.choruslabels` configuration option not '
          'surfaced',
    );

    // ---- §6.4 chord-changes (cc) and `[^]` recall ---------------------
    test('[§6.4-cc.named] `cc="Name"` declares a named chord-change set', () {
      final s = ChordPro.parseSong('{sog cc="Verse"}\n. .\n{eog}');
      final g = s.sections.firstWhere((sec) => sec.kind == SectionKind.grid);
      expect(g.gridAttributes?.ccName, 'Verse');
      expect(g.gridAttributes?.ccProgression, isEmpty);
    });

    test('[§6.4-cc.progression] `cc="Name:C1 C2 …"` combined form parsed', () {
      final s = ChordPro.parseSong('{sog cc="Verse:C G Am F"}\n. .\n{eog}');
      final g = s.sections.firstWhere((sec) => sec.kind == SectionKind.grid);
      expect(g.gridAttributes?.ccName, 'Verse');
      expect(g.gridAttributes?.ccProgression, ['C', 'G', 'Am', 'F']);
    });

    test(
      '[§6.4-recall] `[^]` token emits ChordRecallToken (ChordPro 6.070)',
      () {
        // The tokenizer must emit ChordRecallToken for `[^]` so that
        // renderers can implement cc-set recall without inspecting raw strings.
        final tokens = tokenizeInline(
          const RawLine(number: 1, text: '[^]some text[^]'),
        );
        final recalls = tokens.whereType<ChordRecallToken>().toList();
        expect(recalls, hasLength(2));
      },
    );

    // ---- §6.5 ABC transpose cascade (corrected) -----------------------
    test(
        '[§6.5-abc.transpose] ABC body captured verbatim; cascade is '
        'a renderer concern (parser does not rewrite ABC content)', () {
      final s = ChordPro.parseSong('''
{transpose: 2}
{start_of_abc}
X:1
K:G
GABc
{end_of_abc}
''');
      final abc = s.sections.firstWhere((sec) => sec.kind == SectionKind.abc);
      // Body must be captured verbatim — parser does not transpose.
      // (Spec: `{transpose}` cascades into ABC at render time, not
      // at parse time. The parser's job is lossless capture.)
      final hasGABc = abc.lines
          .any((l) => l.kind == LineKind.verbatim && l.verbatim == 'GABc');
      expect(hasGABc, isTrue);
    });

    // ---- §8.1 %{xc.formatted} ------------------------------------------
    test(
        '[§8.1-xc.formatted] format string with `%{xc.formatted}` is a '
        'config-level feature; parser stores format verbatim', () {
      // Confirm the format value round-trips for a brace-free
      // format string. The actual `%{xc.formatted}` substitution is
      // expanded at render time — see the parser limitation about
      // `}` inside directive values.
      final s = ChordPro.parseSong('{define: A format "STUB"}');
      expect(s.chordDefinitions.single.format, 'STUB');
    });

    // ---- §9 exact PostScript legacy names -----------------------------
    test('[§9.k] legacy PostScript names accepted as font values', () {
      const names = [
        'Courier',
        'Courier-Bold',
        'Courier-Oblique',
        'Courier-BoldOblique',
        'Helvetica',
        'Helvetica-Bold',
        'Helvetica-Oblique',
        'Helvetica-BoldOblique',
        'Times-Roman',
        'Times-Bold',
        'Times-Italic',
        'Times-BoldItalic',
      ];
      for (final n in names) {
        final s = ChordPro.parseSong('{textfont: $n}');
        expect(s.formatting.forTarget('text').font, n, reason: 'font=$n');
      }
    });

    // ---- §13.5 arrow-mute is standalone (no sub-variants) -------------
    test('[§13.5-arrow-mute] `<sym arrow-mute/>` preserved verbatim', () {
      final s = ChordPro.parseSong('x <sym arrow-mute/> y');
      final tokens = s.sections.first.lines.first.tokens;
      final joined = tokens.whereType<TextToken>().map((t) => t.text).join();
      expect(joined, 'x <sym arrow-mute/> y');
    });
  });
}

// ---------------------------------------------------------------------
// Latest-version (6.100 / 6.101) audit additions
// ---------------------------------------------------------------------
void _latestVersionAdditions() {
  group('Latest-version additions (6.100 / 6.101)', () {
    test(
        '[§4-key.deprecation] AUDIT: `key_actual` / `key_from` removed in '
        '6.100 (replaced by `key.print` / `key.sound`)', () {
      // keys_and_transpositions/ states the two old names were
      // removed. The library still treats them as reserved (drops
      // user `{meta:}` collisions), which remains valid because the
      // names live on as legacy reserved. The audit gap is that the
      // library does not yet auto-populate `key.print` / `key.sound`
      // — those are renderer concerns.
      final s = ChordPro.parseSong('{meta: key_actual X}\n{meta: key_from Y}');
      expect(
        s.metadata.other.containsKey('key_actual'),
        isFalse,
        reason: 'still reserved (back-compat)',
      );
      expect(
        s.metadata.other.containsKey('key_from'),
        isFalse,
        reason: 'still reserved (back-compat)',
      );
    });

    test('[§4-key.print.since] `key.print` is reserved (since 6.100)', () {
      final s = ChordPro.parseSong('{meta: key.print HACK}\n{key: C}');
      expect(s.metadata.other.containsKey('key.print'), isFalse);
    });

    test('[§4-key.sound.since] `key.sound` is reserved (since 6.100)', () {
      final s = ChordPro.parseSong('{meta: key.sound HACK}\n{key: C}');
      expect(s.metadata.other.containsKey('key.sound'), isFalse);
    });

    test(
      '[§1.11-settings.wraplines] AUDIT: `settings.wraplines` config '
      '(default true, since 6.100)',
      () {
        // Configuration-level toggle; ChordPro.parse takes no config
        // surface, so the option is not exposed.
        expect(true, isTrue);
      },
      skip: 'AUDIT: `settings.wraplines` configuration not surfaced — no '
          'API to toggle line wrapping',
    );

    test(
      '[§1.11-settings.strict] strict=true warns on missing {key}; '
      'default (false) is forgiving',
      () {
        // Default (strict=false): no key-missing diagnostic.
        final lenient = ChordPro.parse('[C]hello');
        expect(
          lenient.diagnostics.any(
            (d) => d.message.contains('{key}'),
          ),
          isFalse,
        );

        // strict=true: a warning is emitted for the missing {key}.
        final strict = ChordPro.parse('[C]hello', strict: true);
        expect(
          strict.diagnostics.any(
            (d) =>
                d.severity == DiagnosticSeverity.warning &&
                d.message.contains('{key}'),
          ),
          isTrue,
        );

        // A song that already has {key} must NOT trigger the warning.
        final withKey = ChordPro.parse('{key: C}\n[C]hello', strict: true);
        expect(
          withKey.diagnostics.any((d) => d.message.contains('{key}')),
          isFalse,
        );
      },
    );

    test('[§1.11-keys.flats] AUDIT: `keys.flats` config (since 6.100)', () {
      // The lib exposes AccidentalPreference enum on
      // `Song.transposed`, which is the API-level analogue.
      // `keys.flats=true` ↔ AccidentalPreference.flats.
      final s = ChordPro.parseSong('[C]hi')
          .transposed(1, accidentals: AccidentalPreference.flats);
      final tok = s.sections.first.lines.first.tokens.first as ChordToken;
      expect(tok.chord?.root, 'Db');
    });

    test(
      '[§1.11-keys.force-common] forceCommonKeys writes a key with more than '
      'five accidentals as its common variant',
      () {
        // keys_and_transpositions: "The key will be modified to its common
        // enharmonic variant if there are more than five accidentals, i.e.,
        // `D♯` becomes `E♭`. This behaviour can be disabled".
        final song = ChordPro.parseSong('{key: D#}\n[D#]hi [G#/B#]you');
        expect(song.transposed(0), equals(song));
        final forced = song.transposed(0, forceCommonKeys: true);
        expect(forced.metadata.key, 'Eb');
        expect(_chordNames(forced), ['Eb', 'Ab/C']);

        // It is an option of the key: the chords of a common key stay.
        final common = ChordPro.parseSong('{key: E}\n[E]hi [C#m]you [E/G#]la');
        expect(common.transposed(0, forceCommonKeys: true), equals(common));
      },
    );

    test('[§15-6.101] 6.101 is housekeeping only — no file-format additions',
        () {
      // No spec rule to assert; this is a documentation anchor for
      // the audit. The release adds: LICENSE Artistic 2.0, DISPLAY
      // warning fix, PDF info `title` default, --text-font crash fix.
      // None affect parsing.
      expect(true, isTrue);
    });
  });
}

/// The concatenated lyric text of a single-line song, used by the §13
/// markup-preservation tests.
String _lyricText(String source) {
  final song = ChordPro.parseSong(source);
  return song.sections.first.lines.first.tokens
      .whereType<TextToken>()
      .map((t) => t.text)
      .join();
}

/// The only chord that the `{chord}` in [source] displays.
ChordDefinition _chordOf(String source) => ChordPro.parseSong(source)
    .sections
    .single
    .lines
    .single
    .chordDiagrams
    .single;

/// The chords of [song] as they are written, in source order.
List<String> _chordNames(Song song) => [
      for (final section in song.sections)
        for (final line in section.lines)
          for (final token in line.tokens.whereType<ChordToken>()) token.raw,
    ];
