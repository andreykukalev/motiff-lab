namespace MotiffLab.MusicCore.Projects;

/// <summary>The path memory (v1.16, project file 22, decision record 0040): the doors passed at each place the player worked.</summary>
public sealed partial record Project
{
    /// <summary>
    /// The places the player worked at, in time order, one to a span (<see cref="PathMemory"/>, a step by
    /// <see cref="PathMemory.WithPathStep"/>); none in a file before 22.
    /// </summary>
    public IReadOnlyList<PathPlace> PathPlaces { get; init; } = [];
}