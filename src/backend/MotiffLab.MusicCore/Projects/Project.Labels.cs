namespace MotiffLab.MusicCore.Projects;

/// <summary>The labels of приёмы the musician put on places of the piece (project file 25, decision record 0044).</summary>
public sealed partial record Project
{
    /// <summary>
    /// The labels, one entry to a place and name, in the order of <see cref="PlaceLabels.Ordered"/>; changed only by the
    /// musician (<see cref="PlaceLabels"/>). None in a file that has no "labels".
    /// </summary>
    public IReadOnlyList<PlaceLabel> Labels { get; init; } = [];
}
