import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

/// Text in brackets that is no chord.
const _words = [
  // Parts of a song.
  'Chorus', 'Bridge', 'Break', 'Coda', 'Ending', 'End', 'Head', //
  'Verse', 'Intro', 'Instrumental', 'Interlude', 'Vamp', //
  // Directions.
  'D.C.', 'D.S.', 'D.C. al Fine', 'D.S. al Coda', 'Fine', 'G.P.', //
  'Fade', 'Fade out', 'Fill', 'Hold', 'Bis', 'CHORUS', 'BREAK', //
  // Players.
  'Bass', 'Band', 'Drums', 'Guitar', 'Banjo', 'Cello', 'Choir', //
  // Other languages.
  'Hra', 'Basy', 'Dohra', 'Dur', 'Ende', 'Gitarre', 'Fin', 'Fa', //
  // Notes to the player.
  'A tempo', 'A capella', 'B section', 'E string', 'C stop', //
  '2x', '3rd', '4th time', //
];

/// What may follow a root in a chord name.
const _suffixes = [
  // Major and minor.
  '', 'maj', 'major', 'M', 'ma', '^', 'm', 'mi', 'min', 'minor', '-', //
  // Sevenths and higher.
  '7', 'm7', 'mi7', 'min7', '-7', 'maj7', 'Maj7', 'MAJ7', 'M7', //
  'ma7', 'MA7', 'j7', '^7', 'Δ', 'Δ7', '△7', '7M', 'm7M', 'mM7', //
  'mmaj7', 'mma7', 'm(maj7)', 'mMaj7', '9', 'maj9', 'm9', '11', //
  '13', '6', 'm6', '69', '6/9', 'm6/9', '7/4', '7th', 'mb6', //
  // Diminished and augmented.
  'dim', 'dim7', '0', '07', 'o', 'o7', '°', '°7', 'º7', 'ø', 'ø7', //
  'h', 'h7', 'm7b5', 'm7-5', 'm7(b5)', 'm7♭5', 'aug', 'aug7', '+', //
  '+7', '7+', '7#5', '7+5', //
  // Altered, suspended, added, left out.
  '7b9', '7#9', '7(#9)', '7(b9,#11)', '7b9b13', '7alt', 'alt', //
  '7#9#5', 'maj7#11', 'sus', 'sus2', 'sus4', 'Sus4', '4', '2', //
  '7sus4', '7sus', '9sus4', '7b9sus', '7susadd3', 'sus2sus4', //
  'add9', 'Add9', 'add2', 'madd9', '(add9)', 'add11', 'add#11', //
  '5', 'no3', '(no3)', '7no5', '7omit3', 'omit5', 'dom7', //
  // Marks beside the chord.
  '*', '!', '↓', "'", '...', ' x2', ' 2x', ' (hold)', '(low)', ' ', //
];

/// The entries of [texts] that are read as a chord.
List<String> _chordsIn(Iterable<String> texts, {bool notesMode = false}) => [
      for (final text in texts)
        if (Chord.tryParse(text, notesMode: notesMode) != null) text,
    ];

/// The chords of [roots] with every suffix, moved up two semitones.
Map<String, String?> _movedUpTwo(Iterable<String> roots) => {
      for (final root in roots)
        for (final suffix in _suffixes)
          '$root$suffix': Chord.tryParse('$root$suffix')?.transpose(2).raw,
    };

/// The chords of [roots] with every suffix, both before and after the move.
Map<String, String> _withSuffixes(Map<String, String> roots) => {
      for (final MapEntry(key: root, value: moved) in roots.entries)
        for (final suffix in _suffixes) '$root$suffix': '$moved$suffix',
    };

void main() {
  group('Chord.tryParse', () {
    test('returns null for a word that starts like a chord', () {
      expect(_chordsIn(_words), isEmpty);
    });

    test('returns null for a lower case word in notes mode', () {
      const words = ['bridge', 'chorus', 'coda', 'fade', 'end'];
      expect(_chordsIn(words, notesMode: true), isEmpty);
    });

    test('reads every common way to write a chord', () {
      const roots = {'C': 'D', 'F#': 'G#', 'Es': 'F'};
      expect(_movedUpTwo(roots.keys), equals(_withSuffixes(roots)));
    });

    test('reads Do as D diminished, as the reference does', () {
      final chord = Chord.tryParse('Do');
      expect(
        chord,
        equals(
          const Chord(
            system: ChordSystem.letter,
            root: 'D',
            quality: 'o',
            raw: 'Do',
          ),
        ),
      );
    });

    test('is quick with a long text that is no chord', () {
      const parts = ['(', ')', '()', '7', 'sus', 'm7', 'b', 'maj'];
      final watch = Stopwatch()..start();
      expect(
        _chordsIn([for (final part in parts) 'C${part * 2000}q']),
        isEmpty,
      );
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    });
  });
}
