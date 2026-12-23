using MotiffLab.MusicCore.Analysis;

namespace MotiffLab.MusicCore.Projects;

/// <summary>How the musician reads the piece where the app read it otherwise or could not (project file 26, decision record 0046).</summary>
public sealed partial record Project
{
    /// <summary>
    /// The chords, keys and sections the musician set, changed only by them (<see cref="Analysis.OwnReading"/>). None in a
    /// file that has no "ownReading".
    /// </summary>
    internal OwnReading OwnReading { get; init; } = OwnReading.None;
}
