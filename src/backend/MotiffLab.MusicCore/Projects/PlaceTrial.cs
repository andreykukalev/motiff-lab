using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// A trial left standing at a place of the piece (project file 28, "tries"; docs/project-file.md, "Version 28"), as the
/// file holds it: a build that plays trials (1.35) reads which variant of which draft it is, this one keeps it whole and
/// knows only where it stands.
/// </summary>
/// <param name="Span">Where it stands; no two of a piece lie over each other.</param>
/// <param name="Raw">Its object in the file, unchanged but for the spaces between its fields.</param>
public sealed record PlaceTrial(TickSpan Span, string Raw);

/// <summary>The trials left standing in the piece (project file 28).</summary>
public sealed partial record Project
{
    /// <summary>The trials in the piece's notes, in time order; none in a file before 28.</summary>
    public IReadOnlyList<PlaceTrial> Tries { get; init; } = [];
}
