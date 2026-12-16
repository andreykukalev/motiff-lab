using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Projects;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// A recording's saved segments, marks and sound through the facade (brief 4.13.10; project file version 24, decision
/// record 0042, within contract 17): the six recording.* calls on a piece with notes, a PDF piece and a piece that is only
/// its recording, each answering the recording's whole state; what the rules refuse is a bad request that changes nothing.
/// </summary>
public class RecordingFacadeTests
{
    private const string Rec = "\"original\": \"src_rec\"";

    private static readonly byte[] s_sound = Encoding.ASCII.GetBytes("RIFF....WAVEfmt the sound of a take");

    private static readonly byte[] s_pdf = Encoding.ASCII.GetBytes("%PDF-1.4\n1 0 obj << /Type /Catalog >> endobj\n%%EOF\n");

    /// <summary>The add of the recording "src_rec", 183.5 s long, its sound sent for the fingerprint alone.</summary>
    private static string AddRecording() =>
        $$"""{"kind": "audio", "fileName": "Live.m4a", "kept": "device", "data": "{{Convert.ToBase64String(s_sound)}}", "durationMs": 183500, "now": "2026-12-16T09:00:00Z"}""";

    /// <summary>Piece 1 of each kind that answers the calls, with the recording "src_rec" of 183.5 s.</summary>
    private static MusicCoreFacade Opened(string kind)
    {
        var facade = new MusicCoreFacade();
        string opened = kind switch
        {
            "piece" => facade.Open("fur-elise.musicxml", Fixture("fur-elise-original.musicxml"), """{"language": "en", "id": "p_notes"}"""),
            "pdf" => facade.Open("Nocturne.pdf", s_pdf, """{"language": "en", "id": "p_pdf", "now": "2026-12-16T08:00:00Z"}"""),
            _ => facade.Open("Live.m4a", s_sound, """{"language": "en", "id": "p_rec", "now": "2026-12-16T09:00:00Z", "recording": {"durationMs": 183500}}"""),
        };
        Assert.Equal(1, Json(opened).GetProperty("piece").GetInt32());
        if (kind != "recording")
        {
            Assert.Equal("src_rec", Call(facade, "sources.original.add", AddRecording()).GetProperty("id").GetString());
        }

        return facade;
    }

    private static string[] Segments(JsonElement answer) => [.. answer.GetProperty("segments").EnumerateArray().Select(static segment =>
        $"{segment.GetProperty("id").GetString()} {segment.GetProperty("startMs").GetInt64()}-{(segment.GetProperty("endMs").ValueKind == JsonValueKind.Null ? "" : segment.GetProperty("endMs").GetInt64())} {segment.GetProperty("name").GetString()}".TrimEnd())];

    private static (int Speed, int Pause, int Semitones, int Cents, bool AsRecorded) Sound(JsonElement answer)
    {
        JsonElement sound = answer.GetProperty("sound");
        return (sound.GetProperty("speedPercent").GetInt32(), sound.GetProperty("pauseMs").GetInt32(), sound.GetProperty("semitones").GetInt32(), sound.GetProperty("cents").GetInt32(), sound.GetProperty("asRecorded").GetBoolean());
    }

    [Theory]
    [InlineData("piece")]
    [InlineData("pdf")]
    [InlineData("recording")]
    public void Every_kind_of_piece_answers_the_recordings_segments_and_sound_and_saves_them(string kind)
    {
        MusicCoreFacade facade = Opened(kind);

        JsonElement none = Call(facade, "recording.segments", $$"""{{{Rec}}}""");
        Assert.Equal(("src_rec", 183_500L), (none.GetProperty("original").GetString(), none.GetProperty("durationMs").GetInt64()));
        Assert.Empty(Segments(none));
        Assert.Equal((100, 0, 0, 0, true), Sound(none));
        Assert.Equal("""{"minSpeedPercent":25,"maxSpeedPercent":150,"maxPauseMs":3000,"maxSemitones":12,"maxCents":50}""", none.GetProperty("limits").GetRawText());

        Call(facade, "recording.segment.add", $$"""{{{Rec}}, "startMs": 42000, "endMs": 58500, "name": "  Bridge ", "now": "2026-12-16T09:01:00Z"}""");
        JsonElement added = Call(facade, "recording.segment.add", $$"""{{{Rec}}, "startMs": 12000, "now": "2026-12-16T09:02:00Z"}""");
        Assert.Equal(["sg_0002 12000-", "sg_0001 42000-58500 Bridge"], Segments(added));
        Assert.Equal("2026-12-16T09:01:00.0000000+00:00", added.GetProperty("segments")[1].GetProperty("createdAt").GetString());
        Assert.Equal((70, 0, 0, 0, false), Sound(Call(facade, "recording.sound.set", $$"""{{{Rec}}, "speedPercent": 70}""")));

        // Every call answers the whole state, and so does the piece saved and opened again.
        JsonElement state = Call(facade, "recording.segments", $$"""{{{Rec}}}""");
        Project saved = Saved(facade);
        Assert.Equal(ProjectFile.Version, Json(Encoding.UTF8.GetString(SavedFile(facade))).GetProperty("version").GetInt32());
        Assert.Equal(["sg_0002", "sg_0001"], saved.RecordingOf("src_rec").Segments.Select(static segment => segment.Id));
        Assert.Equal(new RecordingSound(70, 0, 0, 0), saved.RecordingOf("src_rec").Sound);
        var again = new MusicCoreFacade();
        Json(again.Open("piece" + ProjectFile.Extension, SavedFile(facade), """{"language": "en"}"""));
        Assert.Equal(state.GetRawText(), Call(again, "recording.segments", $$"""{{{Rec}}}""").GetRawText());
    }

    [Fact]
    public void A_segment_is_renamed_moved_made_a_mark_and_back_and_what_is_not_sent_stays()
    {
        MusicCoreFacade facade = Opened("recording");
        Call(facade, "recording.segment.add", $$"""{{{Rec}}, "startMs": 42000, "endMs": 58500, "name": "Bridge", "now": "2026-12-16T09:01:00Z"}""");

        Assert.Equal(["sg_0001 42000-58500 The turn"], Segments(Call(facade, "recording.segment.change", $$"""{{{Rec}}, "id": "sg_0001", "name": "The turn"}""")));
        Assert.Equal(["sg_0001 40000-58500 The turn"], Segments(Call(facade, "recording.segment.change", $$"""{{{Rec}}, "id": "sg_0001", "startMs": 40000}""")));
        Assert.Equal(["sg_0001 40000-60000"], Segments(Call(facade, "recording.segment.change", $$"""{{{Rec}}, "id": "sg_0001", "name": "", "endMs": 60000}""")));
        // An end sent as null makes it a mark at its start; an end sent again a segment.
        Assert.Equal(["sg_0001 40000-"], Segments(Call(facade, "recording.segment.change", $$"""{{{Rec}}, "id": "sg_0001", "endMs": null}""")));
        JsonElement changed = Call(facade, "recording.segment.change", $$"""{{{Rec}}, "id": "sg_0001", "name": "Coda", "startMs": 170000, "endMs": 183500}""");
        Assert.Equal(["sg_0001 170000-183500 Coda"], Segments(changed));
        Assert.Equal("2026-12-16T09:01:00.0000000+00:00", changed.GetProperty("segments")[0].GetProperty("createdAt").GetString());
    }

    [Fact]
    public void A_segment_removed_is_answered_and_put_back_as_it_was()
    {
        MusicCoreFacade facade = Opened("recording");
        Call(facade, "recording.segment.add", $$"""{{{Rec}}, "startMs": 42000, "endMs": 58500, "name": "Bridge", "now": "2026-12-16T09:01:00Z"}""");
        JsonElement before = Call(facade, "recording.segment.add", $$"""{{{Rec}}, "startMs": 12000, "now": "2026-12-16T09:02:00Z"}""");

        JsonElement removed = Call(facade, "recording.segment.remove", $$"""{{{Rec}}, "id": "sg_0001"}""");

        Assert.Equal(["sg_0002 12000-"], Segments(removed));
        Assert.Equal("""{"id":"sg_0001","name":"Bridge","startMs":42000,"endMs":58500,"createdAt":"2026-12-16T09:01:00.0000000+00:00"}""", removed.GetProperty("removed").GetRawText().Replace("\\u002B", "+", StringComparison.Ordinal));
        JsonElement restored = Call(facade, "recording.segment.add", $$"""{{{Rec}}, "restore": {{removed.GetProperty("removed").GetRawText()}}}""");
        Assert.Equal(before.GetProperty("segments").GetRawText(), restored.GetProperty("segments").GetRawText());
        Assert.False(restored.TryGetProperty("removed", out _));
        // Put back twice, or a mark's own shape put back, is refused or kept as it was.
        Assert.Equal("badRequest", Error(facade, "recording.segment.add", $$"""{{{Rec}}, "restore": {{removed.GetProperty("removed").GetRawText()}}}"""));
        JsonElement mark = Call(facade, "recording.segment.remove", $$"""{{{Rec}}, "id": "sg_0002"}""").GetProperty("removed");
        Assert.Equal(JsonValueKind.Null, mark.GetProperty("endMs").ValueKind);
        Assert.Equal(before.GetProperty("segments").GetRawText(), Call(facade, "recording.segment.add", $$"""{{{Rec}}, "restore": {{mark.GetRawText()}}}""").GetProperty("segments").GetRawText());
    }

    [Fact]
    public void The_sound_is_set_one_setting_at_a_time_and_reset_whole_or_its_pitch_alone()
    {
        MusicCoreFacade facade = Opened("recording");

        Assert.Equal((70, 0, 0, 0, false), Sound(Call(facade, "recording.sound.set", $$"""{{{Rec}}, "speedPercent": 70}""")));
        Assert.Equal((70, 2000, -2, 15, false), Sound(Call(facade, "recording.sound.set", $$"""{{{Rec}}, "pauseMs": 2000, "semitones": -2, "cents": 15}""")));
        Assert.Equal((25, 3000, 12, -50, false), Sound(Call(facade, "recording.sound.set", $$"""{{{Rec}}, "speedPercent": 25, "pauseMs": 3000, "semitones": 12, "cents": -50}""")));
        Assert.Equal((25, 3000, 0, 0, false), Sound(Call(facade, "recording.sound.reset", $$"""{{{Rec}}, "what": "pitch"}""")));
        Assert.Equal(new RecordingSound(25, 3000, 0, 0), Saved(facade).RecordingOf("src_rec").Sound);
        Assert.Equal((100, 0, 0, 0, true), Sound(Call(facade, "recording.sound.reset", $$"""{{{Rec}}, "what": "all"}""")));
        Call(facade, "recording.sound.set", $$"""{{{Rec}}, "cents": 5}""");
        Assert.Equal((100, 0, 0, 0, true), Sound(Call(facade, "recording.sound.reset", $$"""{{{Rec}}}""")));
        Assert.Empty(Saved(facade).Sources.Recordings);
    }

    [Theory]
    [InlineData("recording.segments", """{}""")]
    [InlineData("recording.segments", """{"original": "src_none"}""")]
    [InlineData("recording.segment.add", """{"original": "src_rec", "now": "2026-12-16T09:05:00Z"}""")]
    [InlineData("recording.segment.add", """{"original": "src_rec", "startMs": -1, "now": "2026-12-16T09:05:00Z"}""")]
    [InlineData("recording.segment.add", """{"original": "src_rec", "startMs": 5000, "endMs": 5000, "now": "2026-12-16T09:05:00Z"}""")]
    [InlineData("recording.segment.add", """{"original": "src_rec", "startMs": 183501, "now": "2026-12-16T09:05:00Z"}""")]
    [InlineData("recording.segment.add", """{"original": "src_rec", "startMs": 100000, "endMs": 183501, "now": "2026-12-16T09:05:00Z"}""")]
    [InlineData("recording.segment.add", """{"original": "src_rec", "restore": {"id": "sg_0001", "startMs": 1000, "createdAt": "2026-12-16T09:01:00.0000000+00:00"}}""")]
    [InlineData("recording.segment.add", """{"original": "src_rec", "restore": {"id": "sg_9", "startMs": 1000, "createdAt": "yesterday"}}""")]
    [InlineData("recording.segment.add", """{"original": "src_rec", "restore": {"id": "sg_9", "createdAt": "2026-12-16T09:01:00.0000000+00:00"}}""")]
    [InlineData("recording.segment.change", """{"original": "src_rec", "name": "No id"}""")]
    [InlineData("recording.segment.change", """{"original": "src_rec", "id": "sg_9999", "name": "None such"}""")]
    [InlineData("recording.segment.change", """{"original": "src_rec", "id": "sg_0001", "startMs": 60000}""")]
    [InlineData("recording.segment.change", """{"original": "src_rec", "id": "sg_0001", "endMs": 200000}""")]
    [InlineData("recording.segment.remove", """{"original": "src_rec", "id": "sg_9999"}""")]
    [InlineData("recording.segment.remove", """{"original": "src_rec"}""")]
    [InlineData("recording.sound.set", """{"original": "src_rec", "speedPercent": 24}""")]
    [InlineData("recording.sound.set", """{"original": "src_rec", "speedPercent": 151}""")]
    [InlineData("recording.sound.set", """{"original": "src_rec", "pauseMs": 3001}""")]
    [InlineData("recording.sound.set", """{"original": "src_rec", "pauseMs": -1}""")]
    [InlineData("recording.sound.set", """{"original": "src_rec", "semitones": 13}""")]
    [InlineData("recording.sound.set", """{"original": "src_rec", "cents": -51}""")]
    [InlineData("recording.sound.reset", """{"original": "src_rec", "what": "speed"}""")]
    [InlineData("recording.sound.reset", """{"original": "src_none"}""")]
    public void What_the_rules_refuse_is_a_bad_request_that_changes_nothing(string call, string request)
    {
        MusicCoreFacade facade = Opened("recording");
        Call(facade, "recording.segment.add", $$"""{{{Rec}}, "startMs": 42000, "endMs": 58500, "name": "Bridge", "now": "2026-12-16T09:01:00Z"}""");
        string before = Call(facade, "recording.sound.set", $$"""{{{Rec}}, "semitones": 2}""").GetRawText();

        Assert.Equal("badRequest", Error(facade, call, request));

        Assert.Equal(before, Call(facade, "recording.segments", $$"""{{{Rec}}}""").GetRawText());
    }

    [Fact]
    public void Only_a_recording_the_piece_has_answers_and_one_whose_length_is_not_known_holds_no_segment_to_it()
    {
        MusicCoreFacade pdf = Opened("pdf");
        Assert.Equal("badRequest", Error(pdf, "recording.segments", """{"original": "src_pdf"}"""));
        Assert.Equal("badRequest", Error(pdf, "recording.sound.set", """{"original": "src_pdf", "speedPercent": 70}"""));

        // A second recording whose length the app could not read: a mark an hour in is kept.
        JsonElement second = Call(pdf, "sources.original.add", """{"kind": "audio", "fileName": "Take 2.m4a", "kept": "device", "now": "2026-12-16T09:10:00Z"}""");
        Assert.Equal("src_rec_2", second.GetProperty("id").GetString());
        JsonElement far = Call(pdf, "recording.segment.add", """{"original": "src_rec_2", "startMs": 3600000, "endMs": 3660000, "now": "2026-12-16T09:11:00Z"}""");
        Assert.Equal(JsonValueKind.Null, far.GetProperty("durationMs").ValueKind);
        Assert.Equal(["sg_0001 3600000-3660000"], Segments(far));
        // Each recording has its own segments and sound, and ids of its own.
        Assert.Empty(Segments(Call(pdf, "recording.segments", $$"""{{{Rec}}}""")));
        Assert.Equal(["sg_0001 1000-"], Segments(Call(pdf, "recording.segment.add", $$"""{{{Rec}}, "startMs": 1000, "now": "2026-12-16T09:12:00Z"}""")));
        Assert.Equal(["src_rec", "src_rec_2"], Saved(pdf).Sources.Recordings.Keys.Order());
    }

    [Fact]
    public void A_recording_removed_answers_no_more_and_the_same_sound_added_again_has_its_segments_and_sound()
    {
        MusicCoreFacade facade = Opened("piece");
        Call(facade, "recording.segment.add", $$"""{{{Rec}}, "startMs": 42000, "endMs": 58500, "name": "Bridge", "now": "2026-12-16T09:01:00Z"}""");
        string before = Call(facade, "recording.sound.set", $$"""{{{Rec}}, "speedPercent": 70, "cents": -10}""").GetRawText();

        Call(facade, "sources.original.remove", """{"id": "src_rec", "now": "2026-12-16T09:30:00Z"}""");

        Assert.Equal("badRequest", Error(facade, "recording.segments", $$"""{{{Rec}}}"""));
        Assert.Equal("badRequest", Error(facade, "recording.segment.add", $$"""{{{Rec}}, "startMs": 1000, "now": "2026-12-16T09:31:00Z"}"""));
        Project removed = Saved(facade);
        Assert.Empty(removed.Sources.Recordings);
        Assert.Equal("Bridge", Assert.Single(Assert.Single(removed.Sources.Removed).Recording.Segments).Name);

        // The removal undone as the app undoes it (the same sound added again) is the recording as it was, in a new session too.
        var again = new MusicCoreFacade();
        Json(again.Open("piece" + ProjectFile.Extension, SavedFile(facade), """{"language": "en"}"""));
        Assert.Equal("src_rec", Call(again, "sources.original.add", AddRecording()).GetProperty("id").GetString());
        Assert.Equal(before, Call(again, "recording.segments", $$"""{{{Rec}}}""").GetRawText());
    }
}
