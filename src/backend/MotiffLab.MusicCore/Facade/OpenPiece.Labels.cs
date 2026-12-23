using System.Text.Json;

using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The labels of приёмы on the places of the open piece (brief 4.11.10, decision record 0044): the project keeps them
/// (<see cref="Project.Labels"/>) and only the musician changes them. An edit never changes the selection, the place the
/// musician stopped at or the phrase to go on from.
/// </summary>
internal sealed partial class OpenPiece
{
    /// <summary>The labels answer (<see cref="Answer.Labels"/>).</summary>
    private void LabelsAnswer(Utf8JsonWriter json) => Answer.Labels(json, Project.Labels, Structure.Own, Piece, Words);

    /// <summary>
    /// labels.edit: one change of the piece's labels, one step for Undo. "add" {"place": {onset, end}, "name"} with "now"
    /// (the label put on the place; one the piece has in another spelling takes that spelling), "remove" {"place", "name"}
    /// (taken off the place), or what <see cref="LabelsRequest.Edited"/> takes for the whole piece ("rename", "delete",
    /// "restore" with "expected"). The answer is the labels with "previous", the state before the edit.
    /// </summary>
    private string EditLabels(Request request)
    {
        IReadOnlyList<PlaceLabel> before = Project.Labels;
        Project = Project with { Labels = LabelsRequest.Edited(before, request, Piece.End, Words) };
        return Answer.Write(json =>
        {
            LabelsAnswer(json);
            Answer.LabelState(json, "previous", before);
        });
    }
}