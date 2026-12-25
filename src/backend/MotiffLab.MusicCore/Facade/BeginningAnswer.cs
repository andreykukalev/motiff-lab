using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>"beginning": the one observation about a piece opened for the first time (<see cref="BeginningReturn"/>; brief 4.7.11).</summary>
internal static class BeginningAnswer
{
    /// <summary>
    /// {"beginning": the fact "structure.beginning", its "places" the beginning first and then where it comes back}, or
    /// null where it does not come back and for a piece the musician has opened before or worked at.
    /// </summary>
    public static string Of(SessionPiece state) => Answer.Write(json => Answer.FactOrNull(
        json, "beginning", IsNew(state.Project) ? BeginningReturn.Of(state.Notes, state.Piece.Meter, state.Doubt(), state.Words) : null, state.Words));

    /// <summary>Whether the piece has no trace of work: no place it was left at, no mark (one on its PDF's pages too), label, bookmark, phrase, correction or version of the musician's.</summary>
    internal static bool IsNew(Project project) =>
        project is { ResumePoints.Count: 0, PathPlaces.Count: 0, Bookmarks.Count: 0, Labels.Count: 0, Observations.Count: 0, Motifs.Count: 0, Variations.Count: 0, Drafts.Count: 0 }
        && project.Marks.IsEmpty && project.DocumentMarks.IsEmpty && project.Sources.Marks.Values.All(marks => marks.IsEmpty) && project.Phrases.IsEmpty && project.OwnReading.IsEmpty && project.Edits.IsEmpty;
}