namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// «Ноты крупнее» (version 1.7, the score-reading spec 4.3; project file 19, "largerNotes"): the step the player chose for
/// a piece, 0 for the A4 layout as it is, each step 10 % larger notes than the one before, and since file version 26 below 0
/// (issue #1332) each 10 % smaller. Only the step is kept; the
/// layout it gives is the app's, the same every time for the same step, page size and orientation (the 1.7 plan's lead
/// decision 2). Ten steps reach 200 %, past the landscape 11″ screen's layout of the spec (about 1.7 times today's notes,
/// step 7).
/// </summary>
internal static class LargerNotes
{
    /// <summary>The smallest step: 60 %.</summary>
    public const int MinStep = -4;

    /// <summary>The largest step: 200 %.</summary>
    public const int MaxStep = 10;

    /// <summary>How much larger each step makes the notes, in per cent of the A4 layout.</summary>
    public const int PercentPerStep = 10;

    /// <summary>Whether <paramref name="step"/> is one the player can choose: <see cref="MinStep"/> to <see cref="MaxStep"/>.</summary>
    public static bool IsValid(int step) => step is >= MinStep and <= MaxStep;

    /// <summary>The size of the notes at <paramref name="step"/>, in per cent of the A4 layout: 100 at step 0.</summary>
    public static int Percent(int step) => 100 + (PercentPerStep * step);

    /// <summary>A step a file holds, brought into <see cref="MinStep"/> to <see cref="MaxStep"/>: a later build's larger one reads as the largest here.</summary>
    public static int Clamped(int step) => Math.Clamp(step, MinStep, MaxStep);

    /// <summary>
    /// The project with the step the player chose here; a later version's step kept as its file held it
    /// (<see cref="ProjectFile.LargerNotesPath"/>) goes with it.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">The step is not <see cref="MinStep"/> to <see cref="MaxStep"/>.</exception>
    public static Project WithLargerNotes(this Project project, int step) => IsValid(step)
        ? project with { LargerNotes = step, UnknownFields = OriginalOperations.Without(project.UnknownFields, ProjectFile.LargerNotesPath) }
        : throw new ArgumentOutOfRangeException(nameof(step), step, $"A step is {MinStep} to {MaxStep}.");
}