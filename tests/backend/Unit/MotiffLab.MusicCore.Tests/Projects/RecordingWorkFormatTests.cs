using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// A recording's segments and sound in the project file (version 24, decision record 0042): "segments" and "sound" in the
/// recording's entry of "originals", never "marks", which builds 1.6 to 1.19 read as the marks on a PDF's pages; none in a
/// file of 23 or earlier; damage refused; a later build's file keeping both as they came; and a removed recording keeping
/// them on its tombstone until the same file brings it back.
/// </summary>
public class RecordingWorkFormatTests
{
    private const string Golden = "v28-recording-work.motiff.json";

    private const string Second = "src_rec_2";

    private const string Third = "src_rec_3";

    private static readonly DateTimeOffset s_now = new(2026, 12, 16, 10, 0, 0, TimeSpan.Zero);

    private static readonly string s_sha = PieceOriginal.Fingerprint("the sound of a take"u8);

    private static readonly string s_thirdSha = PieceOriginal.Fingerprint("the sound of a third take"u8);

    private static PieceOriginal Take(string id, string name, string sha, long? durationMs) =>
        new(id, OriginalKind.Audio, name, OriginalKept.Device, s_now.AddMinutes(5)) { Sha256 = sha, DurationMs = durationMs };

    /// <summary>
    /// A piece that is only its recordings: the first with two segments, a mark and a changed sound; a second whose length
    /// is not known, with a mark far into it and a fine tuning; a third removed with its segment.
    /// </summary>
    internal static Project Worked()
    {
        Project piece = Project.CreateRecording("p_9c1d2e3f4a5b4c6d8e7f0a1b2c3d4e5f", "Etude in E.m4a", 183_500, s_sha, 2_940_000, HoldingDevice.Ipad, s_now);
        RecordingWork first = RecordingWork.Empty
            .Add(42_000, 58_500, "Bridge", s_now.AddMinutes(1), IdSource.Numbered, 183_500)
            .Add(12_000, null, null, s_now.AddMinutes(2), IdSource.Numbered, 183_500)
            .Add(12_000, 20_000, "Тема, первые такты", s_now.AddMinutes(3), IdSource.Numbered, 183_500);
        return piece
            .WithRecording(PieceOriginal.RecordingId, first with { Sound = new RecordingSound(70, 2000, -2, 0) })
            .AddOriginal(Take(Second, "Take 2.m4a", PieceOriginal.Fingerprint("the sound of another take"u8), null), null)
            .WithRecording(Second, RecordingWork.Empty.Add(900_000, null, "Where it slows", s_now.AddMinutes(6), IdSource.Numbered, null) with { Sound = new RecordingSound(100, 0, 0, 15) })
            .AddOriginal(Take(Third, "Take 3.m4a", s_thirdSha, 61_000), null)
            .WithRecording(Third, RecordingWork.Empty.Add(1_000, 9_000, "Ending", s_now.AddMinutes(7), IdSource.Numbered, 61_000) with { Sound = new RecordingSound(50, 0, 0, 0) })
            .RemoveOriginal(Third, s_now.AddMinutes(30));
    }

    private static JsonObject File() => JsonNode.Parse(GoldenFiles.Kept(Golden))!.AsObject();

    private static JsonObject Entry(JsonObject file, string id) => file["originals"]!.AsArray().Single(original => original!["id"]!.GetValue<string>() == id)!.AsObject();

    private static Project Read(JsonNode file) => ProjectFile.Read(Encoding.UTF8.GetBytes(file.ToJsonString()));

    private static JsonObject Written(Project project) => JsonNode.Parse(ProjectFile.Write(project))!.AsObject();

    [Fact]
    public void The_file_written_is_the_golden_and_reads_back_as_the_same_segments_and_sound()
    {
        GoldenFiles.AssertIs(Golden, ProjectFile.Write(Worked()), ["v24-recording-work.motiff.json", "v25-recording-work.motiff.json", "v26-recording-work.motiff.json", "v27-recording-work.motiff.json"]);

        Project read = ProjectFile.Read(GoldenFiles.Kept(Golden));
        Assert.True(read.IsOnlyRecording);
        Assert.Equal(Worked().RecordingOf(PieceOriginal.RecordingId), read.RecordingOf(PieceOriginal.RecordingId));
        Assert.Equal(Worked().RecordingOf(Second), read.RecordingOf(Second));
        Assert.Equal(["sg_0002", "sg_0003", "sg_0001"], read.RecordingOf(PieceOriginal.RecordingId).Segments.Select(static segment => segment.Id));
        Assert.Equal(new RecordingSound(70, 2000, -2, 0), read.RecordingOf(PieceOriginal.RecordingId).Sound);
        // The second take's length is not known: its mark is kept wherever it is.
        Assert.Null(read.FindOriginal(Second)!.DurationMs);
        Assert.Equal(900_000, Assert.Single(read.RecordingOf(Second).Segments).StartMs);
        Assert.Equal(Worked().Sources.Removed, read.Sources.Removed);
        Assert.Equal("Ending", Assert.Single(Assert.Single(read.Sources.Removed).Recording.Segments).Name);
        // The copy saved online carries them, as it carries the marks on a PDF's pages.
        Assert.Equal(read.Sources.Recordings, ProjectFile.Read(ProjectFile.Write(read.ForOnline()!)).Sources.Recordings);
    }

    [Fact]
    public void They_are_fields_of_the_recordings_entry_written_last_and_only_where_they_say_something()
    {
        JsonObject first = Entry(File(), PieceOriginal.RecordingId);

        Assert.Equal(["segments", "sound"], first.Select(static field => field.Key).TakeLast(2));
        Assert.Equal("""{"id":"sg_0002","startMs":12000,"createdAt":"2026-12-16T10:02:00.0000000+00:00"}""", first["segments"]![0]!.ToJsonString(new() { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Assert.Equal(["id", "name", "startMs", "endMs", "createdAt"], first["segments"]![1]!.AsObject().Select(static field => field.Key));
        // Each setting only when it is not as recorded, so two devices' changes of different ones merge.
        Assert.Equal("""{"speedPercent":70,"pauseMs":2000,"semitones":-2}""", first["sound"]!.ToJsonString());
        Assert.Equal("""{"cents":15}""", Entry(File(), Second)["sound"]!.ToJsonString());
        // On a tombstone they follow "removed", where the builds that do not know them write them back.
        Assert.Equal(["removed", "segments", "sound"], Entry(File(), Third).Select(static field => field.Key).TakeLast(3));
        // Builds 1.6 to 1.19 read "marks" of any original as the marks on a PDF's pages: a recording never has the field.
        Assert.All(File()["originals"]!.AsArray(), original => Assert.False(original!.AsObject().ContainsKey("marks")));

        JsonObject plain = Written(Worked().WithRecording(PieceOriginal.RecordingId, RecordingWork.Empty));
        Assert.False(Entry(plain, PieceOriginal.RecordingId).ContainsKey("segments"));
        Assert.False(Entry(plain, PieceOriginal.RecordingId).ContainsKey("sound"));
    }

    [Fact]
    public void A_file_of_version_23_has_none_and_is_written_with_only_its_version_and_phrases_changed()
    {
        byte[] earlier = GoldenFiles.Kept("v23-recording.motiff.json");

        Project read = ProjectFile.Read(earlier);

        Assert.Empty(read.Sources.Recordings);
        Assert.True(read.RecordingOf(PieceOriginal.RecordingId).IsEmpty);
        JsonObject expected = GoldenFiles.AsThisVersion(JsonNode.Parse(earlier)!.AsObject());
        Assert.True(JsonNode.DeepEquals(expected, Written(read)), "the version 23 file is written back with only its version and its phrases changed");
    }

    [Theory]
    [InlineData("""{"startMs": 0, "createdAt": "2026-12-16T10:00:00+00:00"}""")]
    [InlineData("""{"id": " ", "startMs": 0, "createdAt": "2026-12-16T10:00:00+00:00"}""")]
    [InlineData("""{"id": "sg_9", "createdAt": "2026-12-16T10:00:00+00:00"}""")]
    [InlineData("""{"id": "sg_9", "startMs": -1, "createdAt": "2026-12-16T10:00:00+00:00"}""")]
    [InlineData("""{"id": "sg_9", "startMs": 1.5, "createdAt": "2026-12-16T10:00:00+00:00"}""")]
    [InlineData("""{"id": "sg_9", "startMs": 500, "endMs": 500, "createdAt": "2026-12-16T10:00:00+00:00"}""")]
    [InlineData("""{"id": "sg_9", "startMs": 500, "endMs": null, "createdAt": "2026-12-16T10:00:00+00:00"}""")]
    [InlineData("""{"id": "sg_9", "name": 7, "startMs": 0, "createdAt": "2026-12-16T10:00:00+00:00"}""")]
    [InlineData("""{"id": "sg_9", "startMs": 0}""")]
    [InlineData("""{"id": "sg_0001", "startMs": 0, "createdAt": "2026-12-16T10:00:00+00:00"}""")]
    [InlineData("\"sg_9\"")]
    public void A_segment_this_version_cannot_read_is_damage(string segment)
    {
        JsonObject file = File();
        Entry(file, PieceOriginal.RecordingId)["segments"]!.AsArray().Add(JsonNode.Parse(segment));

        ProjectFileException refused = Assert.Throws<ProjectFileException>(() => Read(file));

        Assert.StartsWith("This project file is damaged", refused.Message);
    }

    [Theory]
    [InlineData("segments", """{"sg_9": 1}""")]
    [InlineData("sound", "[70]")]
    [InlineData("sound", """{"speedPercent": "slow"}""")]
    [InlineData("sound", """{"cents": 0.5}""")]
    public void Segments_that_are_no_list_and_a_sound_that_is_no_whole_numbers_are_damage(string field, string value)
    {
        JsonObject file = File();
        Entry(file, PieceOriginal.RecordingId)[field] = JsonNode.Parse(value);

        Assert.Throws<ProjectFileException>(() => Read(file));
    }

    [Fact]
    public void A_sound_outside_its_limits_reads_as_the_nearest_and_a_segment_is_not_held_to_the_recordings_length()
    {
        JsonObject file = File();
        JsonObject first = Entry(file, PieceOriginal.RecordingId);
        first["sound"] = JsonNode.Parse("""{"speedPercent": 400, "pauseMs": -5, "semitones": -24, "cents": 99}""");
        first["segments"]![2]!["endMs"] = 999_000;

        RecordingWork read = Read(file).RecordingOf(PieceOriginal.RecordingId);

        Assert.Equal(new RecordingSound(150, 0, -12, 50), read.Sound);
        // Two devices' copies merged may hold a segment past the length one of them knew: the file still opens.
        Assert.Equal(999_000, read.Find("sg_0001")!.EndMs);
        Assert.False(read.Find("sg_0001")!.IsWithin(183_500));
        // A sound with no setting is the recording as it is.
        first["sound"] = new JsonObject();
        Assert.Equal(RecordingSound.AsRecorded, Read(file).RecordingOf(PieceOriginal.RecordingId).Sound);
    }

    [Fact]
    public void An_unknown_field_of_a_recording_is_kept_after_them_and_the_two_on_another_original_are_a_later_builds()
    {
        JsonObject file = File();
        Entry(file, PieceOriginal.RecordingId)["future"] = 5;
        Entry(file, Third)["future"] = 6;
        Assert.True(JsonNode.DeepEquals(file, Written(Read(file))), "the unknown fields of a recording and of its tombstone are written back");
        Assert.Equal("future", Entry(Written(Read(file)), PieceOriginal.RecordingId).Last().Key);

        // On an original that is no recording this build reads neither: they are a later build's fields, kept as they came.
        Project pdf = Project.CreateDocument("p_pdf", "Nocturne.pdf", OriginalOperationsTests.s_pdf, s_now);
        JsonObject other = Written(pdf);
        other["originals"]![0]!["segments"] = JsonNode.Parse("""[{"page": 1}]""");
        other["originals"]![0]!["sound"] = "as a later build has it";
        Project read = Read(other);
        Assert.Empty(read.Sources.Recordings);
        Assert.True(JsonNode.DeepEquals(other, Written(read)), "a later build's fields of a PDF are written back");
    }

    [Fact]
    public void A_later_builds_file_keeps_both_fields_as_they_came_and_shows_what_this_build_can_read()
    {
        JsonObject file = File();
        file["version"] = ProjectFile.Version + 1;
        JsonObject first = Entry(file, PieceOriginal.RecordingId);
        first["segments"]!.AsArray().Add(JsonNode.Parse("""{"id": "sg_loop", "startMs": 5000, "endMs": 4000, "loop": "back", "createdAt": "2027-01-10T10:00:00+00:00"}"""));
        first["segments"]![0]!["colour"] = "amber";
        first["sound"]!["speedPercent"] = 200;
        first["sound"]!["formant"] = true;
        Entry(file, Second)["sound"] = "as recorded, spelled another way";
        Entry(file, Third)["segments"] = JsonNode.Parse("""{"sg_1": "another shape"}""");

        Project read = Read(file);

        Assert.True(read.IsReadOnly);
        Assert.True(JsonNode.DeepEquals(file, Written(read)), "the later build's segments and sound are written back as they came");
        RecordingWork shown = read.RecordingOf(PieceOriginal.RecordingId);
        Assert.Equal(["sg_0002", "sg_0003", "sg_0001"], shown.Segments.Select(static segment => segment.Id));
        Assert.Equal(new RecordingSound(150, 2000, -2, 0), shown.Sound);
        Assert.Equal(RecordingSound.AsRecorded, read.RecordingOf(Second).Sound);
        Assert.Empty(Assert.Single(read.Sources.Removed).Recording.Segments);
        Assert.Throws<ProjectFileException>(() => ProjectFile.Save(read));
    }

    [Fact]
    public void A_recording_removed_keeps_its_segments_and_sound_on_its_tombstone_and_the_same_file_brings_them_back()
    {
        Project worked = Worked();
        RecordingWork second = worked.RecordingOf(Second);

        Project removed = worked.RemoveOriginal(Second, s_now.AddHours(1));

        Assert.False(removed.Sources.Recordings.ContainsKey(Second));
        Assert.True(removed.RecordingOf(Second).IsEmpty);
        RemovedOriginal tombstone = removed.Sources.Removed.Single(each => each.Original.Id == Second);
        Assert.Equal(second, tombstone.Recording);
        Project read = ProjectFile.Read(ProjectFile.Write(removed));
        Assert.Equal(removed.Sources.Removed, read.Sources.Removed);
        Assert.Equal(ProjectFile.Write(removed), ProjectFile.Write(read));

        // The same sound added again, under whatever id the app proposes, is the recording it was.
        Project revived = read.AddOriginal(Take("src_rec_9", "Take 2 again.m4a", tombstone.Original.Sha256!, null), null);
        Assert.Equal(second, revived.RecordingOf(Second));
        Assert.Null(revived.FindOriginal("src_rec_9"));
        Assert.DoesNotContain(revived.Sources.Removed, each => each.Original.Id == Second);
        // The third take, removed in the golden itself, comes back from the file the same way.
        Project third = ProjectFile.Read(GoldenFiles.Kept(Golden)).AddOriginal(Take("src_rec_9", "Take 3.m4a", s_thirdSha, 61_000), null);
        Assert.Equal((new RecordingSound(50, 0, 0, 0), "Ending"), (third.RecordingOf(Third).Sound, Assert.Single(third.RecordingOf(Third).Segments).Name));
        Assert.Empty(third.Sources.Removed);
    }

    [Fact]
    public void Work_is_kept_only_for_a_recording_the_piece_has_and_nothing_made_is_no_entry()
    {
        Project worked = Worked();

        Assert.Throws<KeyNotFoundException>(() => worked.WithRecording("src_none", RecordingWork.Empty));
        Assert.Throws<KeyNotFoundException>(() => worked.WithRecording(Third, RecordingWork.Empty));
        Project pdf = Project.CreateDocument("p_pdf", "Nocturne.pdf", OriginalOperationsTests.s_pdf, s_now);
        Assert.Throws<KeyNotFoundException>(() => pdf.WithRecording(PieceOriginal.DocumentId, RecordingWork.Empty));
        Assert.False(worked.WithRecording(Second, RecordingWork.Empty).Sources.Recordings.ContainsKey(Second));
        Assert.NotEqual(worked.Sources, worked.WithRecording(Second, RecordingWork.Empty).Sources);
    }
}