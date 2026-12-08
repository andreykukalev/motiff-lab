namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The path memory (v1.16 plan item 4, project file 22, decision record 0040; contract 17, calls added): "path" answers the
/// places the player worked at and "path.step" keeps a door passed at a span, saved with the piece by project.save; the
/// answers are <see cref="PathAnswer"/>'s.
/// </summary>
internal sealed partial class OpenPiece
{
    /// <summary>"path.step": the door passed at the span (<see cref="PathAnswer.Step"/>). Changes the project.</summary>
    private string KeepPathStep(Request request)
    {
        Project = PathAnswer.Step(Project, request);
        return PathPlaces(request);
    }

    /// <summary>"path": the places worked at (<see cref="PathAnswer.Places"/>).</summary>
    private string PathPlaces(Request request) => PathAnswer.Places(request, Project, Structure.Sections, Piece.Meter, Words);
}