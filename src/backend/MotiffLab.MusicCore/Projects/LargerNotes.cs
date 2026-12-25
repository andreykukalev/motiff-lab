namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// «Размер нот» of the versions before 1.28 (project file 19, "largerNotes"): the step the musician had chosen for a piece, each
/// 10 % larger notes than the one before. «Тактов в строке» replaced it (decision record 0047): the step is only read, so that
/// the piece opens on lines nearest to those it stood on. It ends as they are written down, but beside the lines of
/// <see cref="LineChoice.Now"/>, of whichever Notes of the piece, which stand at that size.
/// </summary>
internal static class LargerNotes
{
    private const int MaxStep = 10;

    private const int PercentPerStep = 10;

    /// <summary>The size of the notes at <paramref name="step"/>, in per cent of the usual: 100 at step 0.</summary>
    public static int Percent(int step) => 100 + (PercentPerStep * step);

    /// <summary>The step nearest to a size in per cent; none, 0, for the usual size and smaller.</summary>
    public static int Nearest(int percent) => Clamped((percent - 100 + (PercentPerStep / 2)) / PercentPerStep);

    /// <summary>A step a file holds, brought into 0 to 10.</summary>
    public static int Clamped(int step) => Math.Clamp(step, 0, MaxStep);

    /// <summary>The project with no step, a later version's kept as its file held it (<see cref="ProjectFile.LargerNotesPath"/>) included.</summary>
    public static Project WithoutLargerNotes(this Project project) =>
        project with { LargerNotes = 0, UnknownFields = OriginalOperations.Without(project.UnknownFields, ProjectFile.LargerNotesPath) };
}