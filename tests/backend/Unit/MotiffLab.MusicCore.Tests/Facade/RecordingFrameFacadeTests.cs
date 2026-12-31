using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// A recording's bars taken from the piece's Notes on the facade (decision record 0037; v1.8 з-5): sources.notes.hear with
/// "reference" and "entered", the "frame" of the notes' ⓘ, sources.notes.frame applying the Notes to a recording already
/// recognised and switching them off, the frame kept in the project file (format 20), and its rhythm and grey notes on the
/// page. On the reference recording of Für Elise (<c>Import/Transcription/Fixtures/README.md</c>), public domain.
/// </summary>
public class RecordingFrameFacadeTests
{
    private static byte[] Fixture(params string[] parts) => File.ReadAllBytes(Path.Combine([AppContext.BaseDirectory, "Import", .. parts]));

    private static JsonElement Json(string text) => JsonDocument.Parse(text).RootElement.Clone();

    private static JsonElement Call(MusicCoreFacade facade, string name, string? request = null)
    {
        JsonElement answer = Json(facade.Call(1, name, request));
        Assert.False(answer.TryGetProperty("error", out JsonElement error), $"{name}: {error}");
        return answer;
    }

    private static string Error(MusicCoreFacade facade, string name, string request) => Json(facade.Call(1, name, request)).GetProperty("error").GetString()!;

    /// <summary>Für Elise opened from its MusicXML, its recording added and heard with the request's extra fields.</summary>
    private static (MusicCoreFacade Facade, JsonElement Heard) Heard(string more)
    {
        MusicCoreFacade facade = WithRecording();
        return (facade, Call(facade, "sources.notes.hear", Hearing(more)));
    }

    /// <summary>Für Elise opened from its MusicXML with its recording added.</summary>
    private static MusicCoreFacade WithRecording()
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("fur-elise.musicxml", Fixture("MusicXml", "Fixtures", "FurElise.musicxml"), """{"language": "en"}"""));
        Call(facade, "sources.original.add", """{"kind": "audio", "fileName": "Live.m4a", "kept": "device", "now": "2026-12-02T10:00:00Z"}""");
        return facade;
    }

    /// <summary>sources.notes.hear of the reference recording, with the request's extra fields.</summary>
    private static string Hearing(string more)
    {
        string midi = Convert.ToBase64String(Fixture("Transcription", "Fixtures", "transkun-fur-elise-played.mid"));
        return $$"""{"original": "src_rec", "engine": "transkun", "milliseconds": 200000, "parts": [{"index": 0, "midi": "{{midi}}"}], "tempo": "live", "now": "2026-12-02T10:01:00Z"{{more}}}""";
    }

    private static Project Saved(MusicCoreFacade facade) => ProjectFile.Read(Encoding.UTF8.GetBytes(facade.Call(1, "project.save")));

    [Fact]
    public void A_recording_heard_with_the_pieces_Notes_is_written_on_their_frame_and_keeps_it_in_the_file()
    {
        (MusicCoreFacade facade, JsonElement heard) = Heard(""", "reference": "n_1", "entered": {"quarterNotesPerMinute": 66}""");

        JsonElement frame = heard.GetProperty("frame");
        Assert.Equal("n_2", frame.GetProperty("id").GetString());
        Assert.True(frame.GetProperty("applied").GetBoolean());
        Assert.Equal("n_1", frame.GetProperty("reference").GetProperty("id").GetString());
        Assert.False(frame.GetProperty("reference").GetProperty("removed").GetBoolean());
        Assert.StartsWith("The bars, metre and beats were inferred from the Notes «", frame.GetProperty("line").GetString(), StringComparison.Ordinal);
        Assert.Equal(JsonValueKind.Null, frame.GetProperty("refused").ValueKind);
        Assert.Equal(66, frame.GetProperty("entered").GetProperty("quarterNotesPerMinute").GetInt32());
        Assert.Equal(JsonValueKind.Null, frame.GetProperty("entered").GetProperty("pickup").ValueKind);
        // Only the piece's own Notes can be the frame: not the notes heard.
        Assert.Equal(["n_1"], frame.GetProperty("offered").EnumerateArray().Select(offered => offered.GetProperty("id").GetString()));
        Assert.Equal(frame.ToString(), Call(facade, "frame", """{"id": "n_2"}""").GetProperty("frame").ToString());

        Project saved = Saved(facade);
        TranscriptionOriginAssert(saved.Sources.Notes.Single().Transcription!, reference: true);
        GridReference reference = saved.Sources.Notes.Single().Transcription!.Bars!.Reference!;
        Assert.Equal("n_1", reference.Notes);
        Assert.Equal(saved.FindOriginal(saved.WorkingProvenance.Original!.Original)!.Sha256, reference.Sha256);
        Assert.NotEmpty(reference.Anchors);
        Assert.NotEmpty(reference.Places);
        // Kept, not worked out again: the file read and written again holds the same frame.
        Assert.Equal(saved.Sources.Notes.Single(), ProjectFile.Read(ProjectFile.Write(saved)).Sources.Notes.Single());
        JsonObject file = JsonNode.Parse(ProjectFile.Write(saved))!.AsObject();
        JsonObject kept = file["notes"]![1]!.AsObject();
        Assert.Equal(["notes", "name", "anchors", "numbers", "matched"], kept["frameReference"]!.AsObject().Select(field => field.Key).Where(field => field != "sha256").Take(5));
        Assert.Equal(66, kept["frameEntered"]!["quarterNotesPerMinute"]!.GetValue<int>());
    }

    private static void TranscriptionOriginAssert(MotiffLab.MusicCore.Import.Transcription.TranscriptionOrigin origin, bool reference)
    {
        Assert.Equal(reference, origin.Bars?.Reference is not null);
        Assert.Equal(66, origin.Entered!.QuarterNotesPerMinute);
    }

    [Fact]
    public void The_frame_is_switched_off_and_applied_again_to_a_recording_already_recognised_with_what_was_entered_kept()
    {
        (MusicCoreFacade facade, JsonElement heard) = Heard(""", "reference": "n_1", "entered": {"quarterNotesPerMinute": 66}""");
        IReadOnlyList<long> bars = Saved(facade).Sources.Notes.Single().Transcription!.Bars!.Beats;

        JsonElement off = Call(facade, "sources.notes.frame", """{"id": "n_2", "reference": null}""").GetProperty("frame");

        Assert.False(off.GetProperty("applied").GetBoolean());
        Assert.Equal(JsonValueKind.Null, off.GetProperty("line").ValueKind);
        Assert.Equal(66, off.GetProperty("entered").GetProperty("quarterNotesPerMinute").GetInt32());
        TranscriptionOriginAssert(Saved(facade).Sources.Notes.Single().Transcription!, reference: false);

        JsonElement on = Call(facade, "sources.notes.frame", """{"id": "n_2", "reference": "n_1"}""").GetProperty("frame");

        Assert.True(on.GetProperty("applied").GetBoolean());
        Assert.Equal(heard.GetProperty("frame").GetProperty("line").GetString(), on.GetProperty("line").GetString());
        Assert.Equal(bars, Saved(facade).Sources.Notes.Single().Transcription!.Bars!.Beats);
        Assert.Equal("badRequest", Error(facade, "sources.notes.frame", """{"id": "n_2"}"""));
        Assert.Equal("badRequest", Error(facade, "sources.notes.frame", """{"id": "n_1", "reference": null}"""));
        Assert.Equal("badRequest", Error(facade, "sources.notes.frame", """{"id": "n_2", "reference": "n_2"}"""));
    }

    /// <summary>Lines written down stood in the bars before: with the bars written again the choice stays, and its lines are counted anew.</summary>
    [Fact]
    public void Lines_chosen_for_a_recording_are_counted_again_when_its_bars_are_written_again()
    {
        (MusicCoreFacade facade, _) = Heard(""", "reference": "n_1", "entered": {"quarterNotesPerMinute": 66}""");
        Call(facade, "sources.makeWorking", """{"id": "n_2"}""");
        Call(facade, "lines.set", """{"choice": "bars", "barsInLine": 4, "spacing": "even"}""");

        Call(facade, "sources.notes.frame", """{"id": "n_2", "reference": null, "entered": {"quarterNotesPerMinute": 132}}""");

        Assert.Empty(Saved(facade).Layout!.Kept);
        JsonElement lines = Call(facade, "lines");
        int[] starts = [.. lines.GetProperty("starts").EnumerateArray().Select(static bar => bar.GetInt32())];
        Assert.Equal(("bars", 4, "even"), (lines.GetProperty("choice").GetString(), lines.GetProperty("barsInLine").GetInt32(), lines.GetProperty("spacing").GetString()));
        Assert.All(starts.Skip(1).Zip(starts.Skip(2)), static pair => Assert.Equal(4, pair.Second - pair.First));
    }

    /// <summary>Notes heard with the player's corrections keep their bars, and the player is told why in their language (lead, з-5).</summary>
    [Theory]
    [InlineData("en", "The bars and rhythm cannot change here: you corrected these notes, and your corrections belong to the bars they were made in.")]
    [InlineData("ru", "Такты и ритм здесь не поменять: в этих нотах есть ваши правки, а они привязаны к тактам, в которых сделаны.")]
    public void Notes_heard_with_corrections_keep_their_bars_and_say_why(string language, string reason)
    {
        (MusicCoreFacade facade, _) = Heard("");
        Project saved = Saved(facade);
        OtherNotes heard = saved.Sources.Notes.Single();
        Note note = new() { Id = "h1", Pitch = new Pitch(60), Span = new TickSpan(Tick.Zero, 480), Velocity = 60, Track = 0, Attribution = Attribution.Imported };
        Project corrected = saved with { Sources = saved.Sources with { Notes = [heard with { Edits = new NoteEditLog([new NoteEdit(note.Id, NoteValues.Of(note), null)]) }] } };

        FacadeException refused = Assert.Throws<FacadeException>(() => FrameRequest.Applied(corrected, Request.Parse("""{"id": "n_2", "reference": "n_1"}"""), Words.For(language)));

        Assert.Equal(("unavailable", reason), (refused.Code, refused.Message));
    }

    [Fact]
    public void Without_a_reference_the_bars_are_guessed_as_before_and_the_reference_Notes_removed_leave_the_frame_marked()
    {
        (MusicCoreFacade facade, JsonElement heard) = Heard("");

        Assert.False(heard.GetProperty("frame").GetProperty("applied").GetBoolean());
        Assert.Equal(JsonValueKind.Null, heard.GetProperty("frame").GetProperty("entered").ValueKind);
        Assert.Null(Saved(facade).Sources.Notes.Single().Transcription!.Bars?.Reference);

        Call(facade, "sources.notes.frame", """{"id": "n_2", "reference": "n_1"}""");
        Call(facade, "sources.makeWorking", """{"id": "n_2"}""");
        Call(facade, "sources.notes.remove", """{"id": "n_1"}""");
        JsonElement frame = Call(facade, "frame").GetProperty("frame");

        Assert.True(frame.GetProperty("reference").GetProperty("removed").GetBoolean());
        Assert.EndsWith("The reference Notes were removed: the bars stay as they were.", frame.GetProperty("line").GetString(), StringComparison.Ordinal);
        Assert.Empty(frame.GetProperty("offered").EnumerateArray());
    }

    /// <summary>
    /// The Notes chosen as the reference removed while the recording is with the server, minutes (р-1): the notes heard are
    /// kept, written by the recording, and the answer says why (0037 section 3), never a bad request that loses the hearing.
    /// So for sources.notes.frame, which the ⓘ sends with the Notes it last read.
    /// </summary>
    [Fact]
    public void Notes_chosen_and_removed_while_the_recording_is_heard_leave_it_kept_and_written_by_the_recording()
    {
        (MusicCoreFacade facade, _) = Heard("");
        Call(facade, "sources.makeWorking", """{"id": "n_2"}""");
        Call(facade, "sources.notes.remove", """{"id": "n_1"}""");
        const string Why = "The Notes chosen as the reference were removed from the piece: the notes are written from the recording";

        JsonElement heard = Call(facade, "sources.notes.hear", Hearing(""", "reference": "n_1", "entered": {"quarterNotesPerMinute": 66}""")).GetProperty("frame");
        JsonElement again = Call(facade, "sources.notes.frame", """{"id": "n_2", "reference": "n_1"}""").GetProperty("frame");

        Assert.Equal(("n_3", false, Why), (heard.GetProperty("id").GetString(), heard.GetProperty("applied").GetBoolean(), heard.GetProperty("refused").GetString()));
        Assert.Equal(66, heard.GetProperty("entered").GetProperty("quarterNotesPerMinute").GetInt32());
        Assert.Equal((false, Why), (again.GetProperty("applied").GetBoolean(), again.GetProperty("refused").GetString()));
        Assert.Equal("n_3", Assert.Single(Saved(facade).Sources.Notes).Id);
        Assert.Equal("Ноты, выбранные опорой, убраны из пьесы — ноты записаны по записи", new FrameFound(null, null, NotesRemoved: true).Refusal(Words.For("ru")));
    }

    [Fact]
    public void The_frames_rhythm_and_grey_notes_reach_the_page()
    {
        (MusicCoreFacade facade, _) = Heard(""", "reference": "n_1" """);
        Call(facade, "sources.makeWorking", """{"id": "n_2"}""");
        byte[] file = Encoding.UTF8.GetBytes(facade.Call(1, "project.save"));
        JsonObject withoutRhythm = JsonNode.Parse(file)!.AsObject();
        withoutRhythm["notes"]![0]!["frameReference"]!.AsObject().Remove("places");
        var plain = new MusicCoreFacade();
        Json(plain.Open("piece" + ProjectFile.Extension, Encoding.UTF8.GetBytes(withoutRhythm.ToJsonString())));

        JsonElement written = Call(facade, "notation");

        Assert.NotEqual(Json(plain.Call(1, "notation")).GetProperty("mei").GetString(), written.GetProperty("mei").GetString());
        IReadOnlyList<string> grey = ProjectFile.Read(file).Transcription!.Bars!.Reference!.Overtones;
        Assert.Equal(grey, written.TryGetProperty("artefacts", out JsonElement artefacts) ? artefacts.EnumerateArray().Select(id => id.GetString()!) : []);
    }

    /// <summary>
    /// A hint's tempo below 1 is no tempo to search by, as before v1.8; one the player entered is a bad request, as it
    /// would be kept in the project file, and so is a negative pickup in either.
    /// </summary>
    [Fact]
    public void A_hints_tempo_below_1_is_ignored_as_before_and_an_entered_one_refused()
    {
        (_, JsonElement hinted) = Heard(""", "hint": {"quarterNotesPerMinute": 0}""");

        Assert.False(hinted.GetProperty("frame").GetProperty("applied").GetBoolean());
        Assert.Equal("badRequest", Error(WithRecording(), "sources.notes.hear", Hearing(""", "entered": {"quarterNotesPerMinute": 0}""")));
        Assert.Equal("badRequest", Error(WithRecording(), "sources.notes.hear", Hearing(""", "hint": {"pickup": -1}""")));
        Assert.Equal("badRequest", Error(WithRecording(), "sources.notes.hear", Hearing(""", "entered": {"pickup": -1}""")));
    }

    /// <summary>The grey notes are the piece's own notes heard: notation of the variation in place answers none (review of з-5).</summary>
    [Fact]
    public void Only_the_pieces_own_notation_answers_the_grey_notes()
    {
        (MusicCoreFacade facade, _) = Heard(""", "reference": "n_1" """);
        Call(facade, "sources.makeWorking", """{"id": "n_2"}""");
        byte[] saved = Encoding.UTF8.GetBytes(facade.Call(1, "project.save"));
        string[] grey = [.. OpenedProject.Open(ProjectFile.Read(saved)).Notes.Take(2).Select(note => note.Id)];
        JsonObject file = JsonNode.Parse(saved)!.AsObject();
        file["notes"]![0]!["frameReference"]!["overtones"] = new JsonArray([.. grey.Select(id => JsonValue.Create(id))]);
        var opened = new MusicCoreFacade();
        Json(opened.Open("piece" + ProjectFile.Extension, Encoding.UTF8.GetBytes(file.ToJsonString())));
        Call(opened, "select", """{"bars": {"first": 1, "last": 2}}""");
        Call(opened, "try", """{"chip": "v1.halfTime"}""");

        Assert.Equal(grey, Call(opened, "notation").GetProperty("artefacts").EnumerateArray().Select(id => id.GetString()!));
        Assert.False(Call(opened, "notation", """{"of": "variation"}""").TryGetProperty("artefacts", out _));
    }

    /// <summary>
    /// Before any recording is heard, the frame call still answers the Notes «Опора ▾» can offer and the metres the player may
    /// enter, beside "frame" (lead, з-5): only the piece's own Notes, never notes heard in a recording.
    /// </summary>
    [Fact]
    public void The_frame_call_answers_the_Notes_offered_and_the_metres_also_before_a_recording_is_heard()
    {
        JsonElement before = Call(WithRecording(), "frame");

        Assert.Equal(JsonValueKind.Null, before.GetProperty("frame").ValueKind);
        JsonElement offered = Assert.Single(before.GetProperty("offered").EnumerateArray());
        Assert.Equal(("n_1", true), (offered.GetProperty("id").GetString(), offered.GetProperty("working").GetBoolean()));
        Assert.False(string.IsNullOrEmpty(offered.GetProperty("name").GetString()));
        Assert.Equal(
            [("2/4", 8), ("3/4", 12), ("4/4", 16), ("3/8", 6), ("6/8", 12)],
            before.GetProperty("signatures").EnumerateArray().Select(signature => (signature.GetProperty("signature").GetString(), signature.GetProperty("sixteenths").GetInt32())));
        JsonElement[] keys = [.. before.GetProperty("keys").EnumerateArray()];
        Assert.Equal((24, "A minor"), (keys.Length, keys[1].GetProperty("name").GetString()));

        (MusicCoreFacade facade, _) = Heard("");
        JsonElement after = Call(facade, "frame", """{"id": "n_2"}""");

        Assert.Equal(after.GetProperty("frame").GetProperty("offered").ToString(), after.GetProperty("offered").ToString());
        Assert.Equal(["n_1"], after.GetProperty("offered").EnumerateArray().Select(notes => notes.GetProperty("id").GetString()));
    }

    /// <summary>
    /// A piece that is only its recording, no notes yet, still answers the frame call (з-6 review 1, 0037 case 2): no frame, no
    /// Notes to offer, and the metres the player may enter.
    /// </summary>
    [Fact]
    public void A_piece_that_is_only_its_recording_answers_the_frame_call_with_the_metres()
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("Etude.m4a", [], """{"id": "p_rec", "now": "2026-12-02T10:00:00Z", "recording": {"durationMs": 60000}}"""));

        JsonElement answer = Call(facade, "frame");

        Assert.Equal(JsonValueKind.Null, answer.GetProperty("frame").ValueKind);
        Assert.Empty(answer.GetProperty("offered").EnumerateArray());
        Assert.Equal(12, answer.GetProperty("signatures").EnumerateArray().Single(signature => signature.GetProperty("signature").GetString() == "3/4").GetProperty("sixteenths").GetInt32());
    }

    /// <summary>A pickup the player enters is shorter than a bar: of the metre entered, else of the longest offered (з-6 review 1).</summary>
    [Theory]
    [InlineData(""" "signature": "3/4", "pickup": 12 """)]
    [InlineData(""" "signature": "3/8", "pickup": 6 """)]
    [InlineData(""" "pickup": 16 """)]
    public void A_pickup_entered_of_a_bar_or_longer_is_refused(string entered)
    {
        Assert.Equal("badRequest", Error(WithRecording(), "sources.notes.hear", Hearing($$""", "entered": {{{entered}}}""")));
    }

    [Fact]
    public void A_pickup_entered_a_16th_short_of_a_bar_is_taken()
    {
        (_, JsonElement heard) = Heard(""", "entered": {"signature": "3/4", "pickup": 11}""");

        Assert.Equal(11, heard.GetProperty("frame").GetProperty("entered").GetProperty("pickup").GetInt32());
    }
}