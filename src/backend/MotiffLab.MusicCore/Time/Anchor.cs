namespace MotiffLab.MusicCore.Time;

/// <summary>
/// A point where the score and the performance agree: this score position sounds at this time of the recording
/// (<c>Performance.PerformanceAlignment</c>; the frame of a recording's bars taken from the piece's Notes, decision record 0037).
/// </summary>
public readonly record struct Anchor(Tick Score, long Microseconds);