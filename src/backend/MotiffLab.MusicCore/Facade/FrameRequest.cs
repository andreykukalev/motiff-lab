using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// A recording's bars taken from the piece's Notes on the facade (decision record 0037; v1.8 з-5): a request's "reference"
/// (the Notes' id) and "entered" (the player's metre, tempo and pickup) read, the notes heard written by them, the frame
/// answered for the recording notes' ⓘ ("frame"), and sources.notes.frame, which applies the Notes to a recording already
/// recognised or switches them off. How the frame is found is <see cref="RecordingFrame"/>'s, how it is kept the project
/// file's; neither belongs here.
/// </summary>
internal static class FrameRequest
{
    /// <summary>The twenty-four keys a musician names, the fewest signs first.</summary>
    private static readonly MusicalKey[] s_keys =
        [.. new[] { 0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6 }.SelectMany(static fifths => new[] { new MusicalKey(fifths, KeyMode.Major), new MusicalKey(fifths, KeyMode.Minor) })];

    /// <summary>
    /// The notes heard written as the request asks, with the grid they are written on: on the frame from the piece's Notes
    /// "reference" names, else on the bars found from the playing ("tempo", "starts", "hint"), what the player "entered"
    /// first in both (0037, section 1).
    /// </summary>
    /// <param name="project">The piece the Notes are in; null for a new piece, which has none.</param>
    public static Written Write(ImportedPiece heard, Request request, Project? project) =>
        Write(heard, request.Text("reference"), LiveTempoRequest.Entered(request), LiveTempoRequest.Of(request), project);

    /// <summary>The notes heard written on the frame from the Notes <paramref name="reference"/> names, else on the bars guessed by <paramref name="search"/>.</summary>
    private static Written Write(ImportedPiece heard, string? reference, GridHint? entered, GridSearch? search, Project? project)
    {
        // р-1: the Notes chosen left the piece while the recording was with the server (minutes): the notes heard are kept,
        // written by the recording, and the player told why, as when too few match (0037 section 3), never refused and lost.
        bool removed = reference is not null && project is not null && PieceViews.Of(project, HoldingDevice.Ipad).Notes.All(listed => listed.Id != reference);
        if (reference is null || removed)
        {
            (BarGrid? guessed, ImportedPiece piece) = RecordingFrame.Guessed(heard, entered, search);
            return new Written(guessed, piece, removed ? new FrameFound(null, null, NotesRemoved: true) : null, entered);
        }

        (ImportedPiece notes, string name, string? sha256) = NotesOf(project ?? throw FacadeException.BadRequest("A new piece has no Notes to take the bars from: leave \"reference\" out."), reference);
        (FrameFound found, BarGrid? bars, ImportedPiece written) = RecordingFrame.Heard(heard, notes, name, entered, search);
        BarGrid? kept = bars?.Reference is { } frame ? bars with { Reference = frame with { Notes = reference, Sha256 = sha256 } } : bars;
        return new Written(kept, written, found, entered);
    }

    /// <summary>
    /// The piece's Notes <paramref name="id"/> names as a frame is taken from them: their notes with their corrections, their
    /// name as the player knows them (theirs, else their original's, else the piece's) and their original's fingerprint.
    /// Notes heard in a recording, and a version compared, are not a frame; Notes no longer in the piece do not reach here.
    /// </summary>
    private static (ImportedPiece Notes, string Name, string? Sha256) NotesOf(Project project, string id)
    {
        SourceNotes listed = PieceViews.Of(project, HoldingDevice.Ipad).Notes.FirstOrDefault(notes => notes.Id == id && notes.Role != NotesRole.Version)
            ?? throw FacadeException.BadRequest($"\"reference\" names the piece's Notes, not a version: \"{id}\" is one.");
        if (listed.Provenance.Op == NotesProvenance.AudioRecognition)
        {
            throw FacadeException.BadRequest("\"reference\" names Notes of the piece, not notes heard in a recording.");
        }

        OpenedProject opened = OpenedProject.Open(project.ViewOf(id, followWork: false));
        PieceOriginal? original = listed.Original is { } from ? project.FindOriginal(from) : null;
        return (opened.Piece with { Notes = opened.Notes }, NameOf(project, listed), original?.Sha256 ?? listed.Provenance.Original?.Sha256);
    }

    /// <summary>The Notes' name as the player knows them: theirs, else their original's, else the piece's file name.</summary>
    private static string NameOf(Project project, SourceNotes listed) =>
        listed.Name ?? (listed.Original is { } from && project.FindOriginal(from) is { } original ? original.Name ?? Path.GetFileNameWithoutExtension(original.FileName) : Path.GetFileNameWithoutExtension(project.FileName));

    /// <summary>
    /// sources.notes.frame (0037; v1.8 з-5): a recording's notes already recognised ("id", the working notes by default)
    /// written again on the frame from the Notes "reference" names, or with "reference": null on the bars found from the
    /// playing (0016) as without Notes; "entered" replaces what the player entered ({} for nothing), else it stays; "tempo",
    /// "starts" and "hint" as for sources.notes.hear (the beat found afresh in each section by default). The notes heard keep
    /// their pitch, time and sound; their Check flags are worked out again on the new bars. Notes with corrections are left
    /// as they are (`unavailable`): a correction is kept in the ticks of the bars it was made on.
    /// </summary>
    /// <returns>The project with the notes written again, and what the Notes gave, null when switched off.</returns>
    public static (Project Project, FrameFound? Found) Applied(Project project, Request request, Words words)
    {
        if (!request.Sends("reference"))
        {
            throw FacadeException.BadRequest("Send \"reference\": the id of the piece's Notes to take the bars from, or null to write them by the recording.");
        }

        string id = request.Text("id") ?? project.NotesId;
        (byte[] midi, TranscriptionOrigin origin, NoteEditLog edits) = Recording(project, id);
        if (edits.Edits.Count > 0)
        {
            // Carrying the corrections over to the new bars is a later item (lead, з-5); until then the bars stay.
            throw FacadeException.Unavailable(words.T(
                "The bars and rhythm cannot change here: you corrected these notes, and your corrections belong to the bars they were made in.",
                "Такты и ритм здесь не поменять: в этих нотах есть ваши правки, а они привязаны к тактам, в которых сделаны."));
        }

        ImportedPiece heard = PieceImporter.Import("recording.mid", midi).Piece ?? throw new InvalidOperationException("The notes heard no longer import.");
        GridHint? entered = request.Sends("entered") ? LiveTempoRequest.Entered(request) : origin.Entered;
        Written written = Write(heard, request.Text("reference"), entered, LiveTempoRequest.Of(request) ?? GridSearch.Live, project);
        TranscriptionOrigin again = origin with { Bars = written.Bars, Entered = entered };
        IReadOnlyList<CheckFlag> check = CheckFlag.FromTranscription(again, midi, written.Piece);
        Project changed = id == project.NotesId
            ? project with { Transcription = again, Check = check, Layout = project.Layout?.InOtherBars() }
            : project with { Sources = project.Sources with { Notes = [.. project.Sources.Notes.Select(other => other.Id == id ? other with { Transcription = again, Check = check, Layout = other.Layout?.InOtherBars() } : other)] } };
        return (changed, written.Found);
    }

    /// <summary>The engine's notes, transcription and corrections of the piece's Notes heard in a recording; a bad request for other Notes.</summary>
    private static (byte[] Midi, TranscriptionOrigin Origin, NoteEditLog Edits) Recording(Project project, string id)
    {
        if (id == project.NotesId && project.HasNotes && project.Transcription is { } working)
        {
            return (project.Source, working, project.Edits);
        }

        return project.Sources.Notes.FirstOrDefault(other => other.Id == id) is { Transcription: { } heard } notes
            ? (notes.Music, heard, notes.Edits)
            : throw FacadeException.BadRequest($"\"id\" names Notes heard in a recording; \"{id}\" are not.");
    }

    /// <summary>
    /// "frame": how the bars of the piece's Notes heard in a recording ("id") were written (0037), for their ⓘ and the
    /// «Распознать» sheet: "applied" (the bars from Notes), "reference" ({"id", "name", "removed"}, null when not applied),
    /// "line" (the line of honesty, «опора удалена» added once the Notes are removed), "overtones" (the row of grey notes),
    /// "artefacts" (their ids), "refused" (why the Notes asked for were not applied, «Совпало 18 % нот…», only in the answer
    /// that asked), "entered" ({"signature", "quarterNotesPerMinute", "pickup"} as entered, null for none) and "offered"
    /// (the Notes that can be the frame: [{"id", "name", "working"}], the working ones first); null for Notes not heard in a recording.
    /// </summary>
    public static void Write(Utf8JsonWriter json, Project project, string id, Words words, FrameFound? found = null)
    {
        TranscriptionOrigin? origin = id == project.NotesId ? project.Transcription : project.Sources.Notes.FirstOrDefault(other => other.Id == id)?.Transcription;
        if (origin is null)
        {
            json.WriteNull("frame");
            return;
        }

        PieceViews views = PieceViews.Of(project, HoldingDevice.Ipad);
        GridReference? reference = origin.Bars?.Reference;
        bool removed = reference?.Notes is { } notes && views.Notes.All(listed => listed.Id != notes);
        json.WriteStartObject("frame");
        json.WriteString("id", id);
        json.WriteBoolean("applied", reference is not null);
        if (reference is null)
        {
            json.WriteNull("reference");
            json.WriteNull("line");
            json.WriteNull("overtones");
        }
        else
        {
            json.WriteStartObject("reference");
            Answer.OptionalText(json, "id", reference.Notes);
            json.WriteString("name", reference.Source);
            json.WriteBoolean("removed", removed);
            json.WriteEndObject();
            json.WriteString("line", removed
                ? $"{reference.Describe(words)} {words.T("The reference Notes were removed: the bars stay as they were.", "Опора удалена: такты остались как были.")}"
                : reference.Describe(words));
            Answer.OptionalText(json, "overtones", reference.OvertonesLine(words));
        }

        JsonWrite.Texts(json, "artefacts", reference?.Overtones ?? []);
        Answer.OptionalText(json, "refused", found?.Refusal(words));
        Entered(json, origin.Entered);
        Offered(json, project, views);
        json.WriteEndObject();
    }

    /// <summary>
    /// What the frame call answers beside "frame", also before Notes are heard in a recording, for «Опора ▾» and what the
    /// player may enter: "offered" (as the frame's) and "signatures" (the metres a grid offers, [{"signature": "3/4", as
    /// "entered" takes it, "sixteenths": its bar in 16ths, which an entered pickup stays shorter than}]) and "keys" (the keys
    /// recording.bars takes, by fifths from none, each signature's major and minor: [{"fifths", "mode", "name"}]). Also on a piece
    /// with no notes yet (<see cref="OpenDocument"/>), there with "frame" null.
    /// </summary>
    public static void Choices(Utf8JsonWriter json, Project project, Words words)
    {
        Offered(json, project, PieceViews.Of(project, HoldingDevice.Ipad));
        json.WriteStartArray("signatures");
        foreach (TimeSignature signature in BarGrid.Signatures)
        {
            json.WriteStartObject();
            json.WriteString("signature", signature.ToString());
            json.WriteNumber("sixteenths", signature.BarSixteenths);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteStartArray("keys");
        foreach (MusicalKey key in s_keys)
        {
            json.WriteStartObject();
            json.WriteNumber("fifths", key.Fifths);
            json.WriteString("mode", key.Mode == KeyMode.Minor ? "minor" : "major");
            json.WriteString("name", key.NameIn(words));
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>"offered": the Notes that can be the frame, [{"id", "name", "working"}], the working ones first: not a version, not heard in a recording.</summary>
    private static void Offered(Utf8JsonWriter json, Project project, PieceViews views)
    {
        json.WriteStartArray("offered");
        foreach (SourceNotes offered in views.Notes.Where(listed => listed.Role != NotesRole.Version && listed.Provenance.Op != NotesProvenance.AudioRecognition))
        {
            json.WriteStartObject();
            json.WriteString("id", offered.Id);
            json.WriteString("name", NameOf(project, offered));
            json.WriteBoolean("working", offered.Role == NotesRole.Working);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>"entered" as the player entered it, each field when given; null for nothing entered.</summary>
    private static void Entered(Utf8JsonWriter json, GridHint? entered)
    {
        if (entered is null)
        {
            json.WriteNull("entered");
            return;
        }

        json.WriteStartObject("entered");
        Answer.OptionalText(json, "signature", entered.Signature?.ToString());
        Answer.OptionalNumber(json, "quarterNotesPerMinute", entered.QuarterNotesPerMinute);
        Answer.OptionalNumber(json, "pickup", entered.Pickup);
        json.WriteEndObject();
    }

    /// <summary>The notes heard as written, the grid they are written on (null for the engine's own), what the Notes gave (null when none were asked for) and what the player entered.</summary>
    internal sealed record Written(BarGrid? Bars, ImportedPiece Piece, FrameFound? Found, GridHint? Entered);
}