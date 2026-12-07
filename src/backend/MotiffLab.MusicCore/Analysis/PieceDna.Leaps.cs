namespace MotiffLab.MusicCore.Analysis;

/// <summary>Piece DNA's hand leaps (v1.15, «Где рука прыгает»): the rule and its words are <see cref="HandLeaps"/>'.</summary>
public sealed partial record PieceDna
{
    /// <summary>Where a hand jumps, the most jumps first, at most <see cref="HandLeaps.MaxPlaces"/>; empty where no hand jumps.</summary>
    public IReadOnlyList<LeapPlace> Leaps { get; init; } = [];
}