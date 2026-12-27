import 'package:chord_pro/chord_pro.dart';
import 'package:test/test.dart';

void main() {
  group('Chord.tryParse', () {
    test('returns null for a word that starts like a chord', () {
      for (final word in [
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
      ]) {
        expect(Chord.tryParse(word), isNull, reason: word);
      }
    });

    test('returns null for a lower case word in notes mode', () {
      for (final word in ['bridge', 'chorus', 'coda', 'fade', 'end']) {
        expect(Chord.tryParse(word, notesMode: true), isNull, reason: word);
      }
    });

    test('reads every common way to write a chord', () {
      for (final suffix in [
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
      ]) {
        for (final (root, moved) in [('C', 'D'), ('F#', 'G#'), ('Es', 'F')]) {
          expect(
            Chord.tryParse('$root$suffix')?.transpose(2).raw,
            equals('$moved$suffix'),
            reason: '$root$suffix',
          );
        }
      }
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
      final watch = Stopwatch()..start();
      for (final part in ['(', ')', '()', '7', 'sus', 'm7', 'b', 'maj']) {
        expect(Chord.tryParse('C${part * 2000}q'), isNull, reason: part);
      }
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    });
  });
}
