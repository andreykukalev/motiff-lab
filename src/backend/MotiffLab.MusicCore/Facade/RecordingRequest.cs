using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The calls of a recording's own screen (brief 4.13.10; project file version 24, decision record 0042): the saved
/// segments and marks of one recording and how it sounds, on a piece with notes, a PDF piece and a piece that is only its
/// recording alike (the receivers of <see cref="SourceRequest.Calls"/>, through <see cref="SourceOwner"/>). Each names the
/// recording by "original", its id among the piece's originals, changes only the project, which <c>project.save</c>
/// writes, and answers the recording's whole state (<see cref="Write"/>), so the screen draws from one answer. The rules
/// and limits are music-core's (<see cref="RecordingWork"/>, <see cref="RecordingSound"/>); what they refuse is a bad request.
/// </summary>
internal static class RecordingRequest
{
    public static readonly FacadeCall<SourceOwner>[] Calls =
    [
        new("recording.segments", static (on, request) => Answer.Write(json => Write(json, on.Get(), request.Required("original")))),
        new("recording.segment.add", static (on, request) => Changed(on, request, (work, length) => request.Has("restore")
            ? work.Restore(Segment(request.Object("restore")), length)
            : work.Add(StartOf(request), request.Long("endMs"), request.Text("name"), request.Now(), on.Ids, length))),
        new("recording.segment.change", static (on, request) => Changed(on, request, (work, length) => work.Change(
            request.Required("id"),
            kept => (request.Sends("name") ? request.Text("name") : kept.Name, request.Long("startMs") ?? kept.StartMs, request.Sends("endMs") ? request.Long("endMs") : kept.EndMs),
            length))),
        new("recording.segment.remove", static (on, request) => Remove(on, request)),
        new("recording.sound.set", static (on, request) => Changed(on, request, (work, _) => work with { Sound = Sound(request, work.Sound) })),
        new("recording.sound.reset", static (on, request) => Changed(on, request, (work, _) => work with { Sound = request.Text("what") switch
        {
            "pitch" => work.Sound.WithPitchReset(),
            null or "all" => RecordingSound.AsRecorded,
            _ => throw FacadeException.BadRequest("\"what\" is \"pitch\" or \"all\"."),
        } })),
    ];

    /// <summary>
    /// The recording's state: {"original", "durationMs" (its length, null when not known: then a segment is not held to
    /// it), "segments": [{"id", "name" (null for none), "startMs", "endMs" (null: a mark at a point), "createdAt"}] in time
    /// order, "sound": {"speedPercent", "pauseMs", "semitones", "cents", "asRecorded"}, "limits" (the sound's, for the
    /// controls)}. A segment another device made may lie past the length this one knows: it is answered as kept.
    /// </summary>
    private static void Write(Utf8JsonWriter json, Project project, string id, Action<Utf8JsonWriter>? more = null)
    {
        PieceOriginal original = Recording(project, id);
        RecordingWork work = project.RecordingOf(id);
        json.WriteString("original", id);
        Answer.OptionalNumber(json, "durationMs", original.DurationMs);
        json.WriteStartArray("segments");
        foreach (RecordingSegment segment in work.Segments)
        {
            WriteSegment(json, segment);
        }

        json.WriteEndArray();
        json.WriteStartObject("sound");
        json.WriteNumber("speedPercent", work.Sound.SpeedPercent);
        json.WriteNumber("pauseMs", work.Sound.PauseMs);
        json.WriteNumber("semitones", work.Sound.Semitones);
        json.WriteNumber("cents", work.Sound.Cents);
        json.WriteBoolean("asRecorded", work.Sound == RecordingSound.AsRecorded);
        json.WriteEndObject();
        json.WriteStartObject("limits");
        json.WriteNumber("minSpeedPercent", RecordingSound.MinSpeedPercent);
        json.WriteNumber("maxSpeedPercent", RecordingSound.MaxSpeedPercent);
        json.WriteNumber("maxPauseMs", RecordingSound.MaxPauseMs);
        json.WriteNumber("maxSemitones", RecordingSound.MaxSemitones);
        json.WriteNumber("maxCents", RecordingSound.MaxCents);
        json.WriteEndObject();
        more?.Invoke(json);
    }

    private static void WriteSegment(Utf8JsonWriter json, RecordingSegment segment)
    {
        json.WriteStartObject();
        json.WriteString("id", segment.Id);
        Answer.OptionalText(json, "name", segment.Name);
        json.WriteNumber("startMs", segment.StartMs);
        Answer.OptionalNumber(json, "endMs", segment.EndMs);
        json.WriteString("createdAt", segment.CreatedAt.ToString("O", CultureInfo.InvariantCulture));
        json.WriteEndObject();
    }

    /// <summary>The live recording "original" names; any other id is a bad request.</summary>
    private static PieceOriginal Recording(Project project, string id) =>
        project.FindOriginal(id) is { Kind: OriginalKind.Audio } original ? original : throw FacadeException.BadRequest($"There is no recording {id} in this piece.");

    /// <summary>The recording's work changed by <paramref name="change"/> (given its length) and kept, answered as its state.</summary>
    private static string Changed(SourceOwner on, Request request, Func<RecordingWork, long?, RecordingWork> change, Action<Utf8JsonWriter>? more = null)
    {
        Project project = on.Get();
        string id = request.Required("original");
        PieceOriginal original = Recording(project, id);
        try
        {
            project = project.WithRecording(id, change(project.RecordingOf(id), original.DurationMs));
        }
        catch (Exception exception) when (exception is ArgumentException or KeyNotFoundException)
        {
            throw FacadeException.BadRequest(exception.Message);
        }

        on.Set(project);
        return Answer.Write(json => Write(json, project, id, more));
    }

    /// <summary>"id": the segment or mark removed, answered also as "removed", which "restore" of recording.segment.add puts back.</summary>
    private static string Remove(SourceOwner on, Request request)
    {
        RecordingSegment? removed = null;
        return Changed(
            on,
            request,
            (work, _) =>
            {
                removed = work.Find(request.Required("id"));
                return work.Remove(request.Required("id"));
            },
            json =>
            {
                json.WritePropertyName("removed");
                WriteSegment(json, removed!);
            });
    }

    private static long StartOf(Request request) => request.Long("startMs") ?? throw FacadeException.BadRequest("Send \"startMs\", where the segment or the mark starts, in milliseconds.");

    /// <summary>A segment as "removed" answers it.</summary>
    private static RecordingSegment Segment(Request entry) => new(
        entry.Required("id"),
        entry.Text("name"),
        StartOf(entry),
        entry.Long("endMs"),
        DateTimeOffset.TryParseExact(entry.Required("createdAt"), "O", CultureInfo.InvariantCulture, DateTimeStyles.None, out DateTimeOffset at) ? at : throw FacadeException.BadRequest("\"createdAt\" is a time as it was answered."));

    /// <summary>Any of "speedPercent", "pauseMs", "semitones" and "cents"; what is not sent stays as it is.</summary>
    private static RecordingSound Sound(Request request, RecordingSound kept) => new(
        request.Int("speedPercent") ?? kept.SpeedPercent,
        request.Int("pauseMs") ?? kept.PauseMs,
        request.Int("semitones") ?? kept.Semitones,
        request.Int("cents") ?? kept.Cents);
}
