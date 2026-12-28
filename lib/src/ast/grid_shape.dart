/// The shape of a grid: how many cells a line has, and how many stand in
/// each margin.
///
/// Spec: <https://www.chordpro.org/chordpro/directives-env_grid/>
class GridShape {
  /// Creates a new [GridShape].
  const GridShape({
    required this.measures,
    this.beats = 1,
    this.leftMargin = 0,
    this.rightMargin = 0,
  });

  /// `1+4x4+1`, the shape of a grid when neither it nor a grid before it in
  /// the song has one.
  static const standard = GridShape(
    leftMargin: 1,
    measures: 4,
    beats: 4,
    rightMargin: 1,
  );

  /// The number of cells for notes on the left.
  final int leftMargin;

  /// The number of measures, or of cells when [beats] is 1. A shape that
  /// names only its cells, `16`, has 16 measures of one beat.
  final int measures;

  /// The number of cells in each measure.
  final int beats;

  /// The number of cells for notes on the right.
  final int rightMargin;

  /// The number of cells between the margins.
  int get cells => measures * beats;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridShape &&
          other.leftMargin == leftMargin &&
          other.measures == measures &&
          other.beats == beats &&
          other.rightMargin == rightMargin;

  @override
  int get hashCode => Object.hash(leftMargin, measures, beats, rightMargin);

  @override
  String toString() => 'GridShape($leftMargin+${measures}x$beats+$rightMargin)';
}
