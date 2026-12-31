using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>The calls on an open piece with notes that the piece answers itself (<see cref="CallRegistry.OnPiece"/>).</summary>
internal sealed partial class OpenPiece
{
    /// <summary>The piece's calls by name, each with its handler here and its flags, a list to a feature.</summary>
    internal static partial class Calls
    {
        /// <summary>The piece: its phrases, notation, playback, roll, tempo and saving.</summary>
        public static readonly FacadeCall<OpenPiece>[] Piece =
        [
            new("piece", static (piece, _) => Answer.Write(json => Answer.Piece(json, piece.Piece, piece.Notes, withNotes: true, piece.Words)), CallFlags.Showing | CallFlags.OpenFirst),
            new("language", static (piece, request) => piece.Language(request), CallFlags.Showing),
            new("phrases", static (piece, _) => Answer.Write(piece.PhrasesAnswer), CallFlags.Showing | CallFlags.OpenFirst),
            new("phrases.edit", static (piece, request) => piece.EditPhrases(request)),
            new("phrases.neighbour", static (piece, request) => piece.PhraseNeighbour(request), CallFlags.Showing),
            new("places.compare", static (piece, request) => PlacesRequest.Compare(request, piece.Notes, piece.Piece.Meter, piece.Piece.End), CallFlags.Showing),
            new("bars.earlier", static (piece, _) => Answer.Write(json => Answer.EarlierBars(json, piece.Piece)), CallFlags.Showing | CallFlags.OpenFirst),
            new("notation", static (piece, request) => piece.Notation(request), CallFlags.Showing | CallFlags.OpenFirst),
            new("guitar.view", static (piece, request) => piece.GuitarView(request), CallFlags.Showing | CallFlags.OpenFirst),
            new("playback", static (piece, request) => piece.Playback(request), CallFlags.Showing | CallFlags.OpenFirst),
            new("playback.clicks", static (piece, request) => piece.Clicks(request), CallFlags.Showing),
            new("playback.chords", static (piece, request) => ChordRoundRequest.Answer(piece.State, piece.InKey(request), request), CallFlags.Showing),
            new("playback.now", static (piece, request) => PlayNowRequest.Answer(piece.State, piece.InKey(request), request), CallFlags.Showing),
            new("tempo.set", static (piece, request) => piece.SetTempo(request), CallFlags.Showing),
            new("beginning", static (piece, _) => BeginningAnswer.Of(piece.State), CallFlags.Showing),
            new("roll", static (piece, request) => piece.Roll(request), CallFlags.Showing | CallFlags.OpenFirst),
            new("project.save", static (piece, request) => piece.Save(request)),
            new("reference.key", static (piece, request) => ReferenceRequest.Key(request, PieceDna.OpeningKey(piece.Notes, piece.Piece.Meter, piece.Piece.Keys, piece.Piece.End, piece.Project.OwnReading))),
        ];

        /// <summary>What the project keeps with the piece: resume points, ideas, settings, Check, pieces, tempo, «Ноты крупнее», the lines, the path memory (the marks and bookmarks: <see cref="Marks"/>).</summary>
        public static readonly FacadeCall<OpenPiece>[] Project =
        [
            new("resume", static (piece, _) => Answer.Write(json => Answer.ResumePoints(json, piece.Project, piece.Piece.Meter)), CallFlags.OpenFirst),
            new("resume.save", static (piece, request) => piece.SaveResumePoint(request)),
            new("resume.rename", static (piece, request) => piece.Resume(project => project.ChangeResumePoint(request.Required("id"), point => point.Rename(request.Text("name"))))),
            new("resume.remove", static (piece, request) => piece.Resume(project => project.RemoveResumePoint(request.Required("id")))),
            new("ideas", static (piece, _) => piece.IdeasAnswer(), CallFlags.OpenFirst),
            new("idea.keep", static (piece, request) => piece.KeepIdea(request)),
            new("idea.rename", static (piece, request) => piece.Ideas(project => project.RenameObservation(request.Required("id"), request.Required("name")))),
            new("idea.note", static (piece, request) => piece.Ideas(project => project.ChangeObservationNote(request.Required("id"), request.Text("note")))),
            new("idea.remove", static (piece, request) => piece.Ideas(project => project.DeleteObservation(request.Required("id")))),
            new("idea.open", static (piece, request) => piece.OpenIdea(request)),
            new("settings", static (piece, _) => Answer.Write(json =>
            {
                Answer.SettingsCatalogue(json);
                Answer.Overrides(json, piece.Project);
            })),
            new("settings.override", static (piece, request) => piece.Change(project => project.OverrideSetting(request.Required("id"), request.Text("value")), json => Answer.Overrides(json, piece.Project))),
            new("project.metadata", static (piece, request) => piece.Change(project => MetadataRequest.Apply(project, request), json => Answer.Project(json, "project", piece.Project))),
            new("check", static (piece, _) => Answer.Write(piece.CheckAnswer), CallFlags.Showing | CallFlags.OpenFirst),
            new("check.resolve", static (piece, request) => piece.Change(project => PiecesRequest.Resolve(project, request), piece.CheckAnswer)),
            new("check.mark", static (piece, request) => piece.Change(project => ReadingMarkRequest.Mark(project, piece.Piece, request), piece.CheckAnswer)),
            new("check.unmark", static (piece, request) => piece.Change(project => ReadingMarkRequest.Unmark(project, request), piece.CheckAnswer)),
            new("pieces.find", static (piece, request) => Answer.Write(json => PiecesRequest.Find(json, piece.Project, piece.Piece, piece.Notes, piece.Words, request))),
            new("pieces.save", static (piece, request) => piece.Change(project => PiecesRequest.Save(project, piece.Piece, piece.Words, request.Now(), piece.Ids, request), json => PiecesRequest.Layer(json, piece.Project, piece.Piece))),
            new("tempo", static (piece, _) => Answer.Write(json => TempoRequest.Write(json, piece.Project, piece.Piece, piece.Words))),
            new("lines", static (piece, _) => Answer.Write(json => LinesRequest.Write(json, piece.Project, piece.Piece)), CallFlags.Showing | CallFlags.OpenFirst),
            new("lines.numbers", static (piece, _) => Answer.Write(json => LinesRequest.WriteNumbers(json, piece.Piece)), CallFlags.Showing | CallFlags.OpenFirst),
            new("lines.set", static (piece, request) => piece.Change(project => LinesRequest.Set(project, piece.Piece, request), json => LinesRequest.Write(json, piece.Project, piece.Piece))),
            new("lines.read", static (piece, request) => piece.Change(project => LinesRequest.Read(project, piece.Piece, request), json => LinesRequest.Write(json, piece.Project, piece.Piece))),
            new("path", static (piece, request) => piece.PathPlaces(request), CallFlags.OpenFirst),
            new("path.step", static (piece, request) => piece.KeepPathStep(request)),
        ];
    }
}