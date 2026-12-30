using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// A recording's frame from the piece's Notes in the project file (version 1.8, project file 20, decision record 0037;
/// docs/project-file.md, "Notes"): "frameReference" and "frameEntered" on the Notes entry, beside "transcription" and after
/// the fields a build of 1.6 or 1.7 knows, so such a build keeps them whole as unknown fields; their shape, what is damage,
/// and the golden that fixes the encoding byte for byte.
/// </summary>
public class RecordingFrameFormatTests
{
    private const string Golden = "v28-frame.motiff.json";

    private static readonly DateTimeOffset s_now = new(2026, 12, 2, 10, 0, 0, TimeSpan.Zero);

    /// <summary>The fields of a Notes entry builds 1.6 and 1.7 read; they keep any other as an unknown field and write it back last.</summary>
    private static readonly string[] s_knownBefore20 = ["id", "name", "fileName", "provenance", "music", "edits", "check", "scan", "transcription", "pageMap", "performance"];

    /// <summary>JSON as the file writes it, «ü» as it is.</summary>
    private static readonly JsonSerializerOptions s_unescaped = new() { Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };

    /// <summary>In a change to the file, the value that removes a field.</summary>
    private const string Removed = "-";

    /// <summary>
    /// A frame with every optional field: the Notes and their fingerprint, a bar outside the Notes, an inserted bar «2а»,
    /// the transposition, the bars laid by the player's metre, a key, a bar without rhythm and the grey notes.
    /// </summary>
    private static GridReference Full() => new("Für Elise (MusicXML)", [new Anchor(new Tick(0), 1_000_000), new Anchor(new Tick(1_920), 3_000_000)],
        [new GridBarNumber(null), new GridBarNumber(1), new GridBarNumber(2), new GridBarNumber(2, 1)])
    {
        Notes = "n_2",
        Sha256 = "9f2c4e6a8b0d1f3e5a7c9e1b3d5f7a9c1e3b5d7f9a1c3e5b7d9f1a3c5e7b9d1f",
        MatchedPercent = 87,
        Transposed = -1,
        BarsEntered = true,
        Keys = [new KeySignature(new Tick(1_920), -1, MotiffLab.MusicCore.Events.KeyMode.Minor)],
        Places = [null, new BeatPlaces(480, 0, [240], 240), new BeatPlaces(480, 0, [160, 320], 160), null],
        Overtones = ["n7", "n12"],
    };

    /// <summary>Four bars of the march heard at 120 BPM a second in, as notes heard in a recording on a frame with every field, with what the player entered.</summary>
    private static Project Heard(GridReference reference, GridHint? entered)
    {
        byte[] midi = Import.Transcription.LivePlaying.Heard(Import.Transcription.LivePlaying.At(1_000_000, 125_000, Import.Transcription.BarGridTests.March().Take(40)));
        var bars = new BarGrid(new Tick(960), 125_000, TimeSignature.CommonTime, [0], null, 4) { Reference = reference };
        return Project.Create("p_7d2e3f4a5b6c4d7e8f9a0b1c2d3e4f5a", "Take.mid", midi, s_now) with
        {
            Transcription = new TranscriptionOrigin("transkun 2", bars) { Entered = entered },
        };
    }

    private static Project Framed() => Heard(Full(), new GridHint(new TimeSignature(3, 4), 66) { Pickup = 2 });

    private static JsonObject Working(byte[] file) => JsonNode.Parse(file)!["notes"]![0]!.AsObject();

    private static Project Read(JsonNode file) => ProjectFile.Read(Encoding.UTF8.GetBytes(file.ToJsonString()));

    [Fact]
    public void The_file_written_is_the_golden_and_reads_back_unchanged() =>
        GoldenFiles.AssertIs(Golden, ProjectFile.Write(Framed()), ["v20-frame.motiff.json", "v21-frame.motiff.json", "v22-frame.motiff.json", "v23-frame.motiff.json", "v24-frame.motiff.json", "v25-frame.motiff.json", "v26-frame.motiff.json", "v27-frame.motiff.json"]);

    [Fact]
    public void A_frame_with_every_field_has_this_shape_and_reads_back_the_same()
    {
        JsonObject notes = Working(ProjectFile.Write(Framed()));

        Assert.Equal(
            """{"notes":"n_2","sha256":"9f2c4e6a8b0d1f3e5a7c9e1b3d5f7a9c1e3b5d7f9a1c3e5b7d9f1a3c5e7b9d1f","name":"Für Elise (MusicXML)","anchors":[[0,1000000],[1920,3000000]],"numbers":[null,1,2,[2,1]],"matched":87,"transposed":-1,"barsEntered":true,"keys":[{"at":1920,"fifths":-1,"mode":"minor"}],"places":[null,{"beat":480,"shift":0,"offsets":[0,240],"shortest":240},{"beat":480,"shift":0,"offsets":[0,160,320],"shortest":160},null],"overtones":["n7","n12"]}""",
            notes["frameReference"]!.ToJsonString(s_unescaped));
        Assert.Equal("""{"signature":"3/4","quarterNotesPerMinute":66,"pickup":2}""", notes["frameEntered"]!.ToJsonString());
        TranscriptionOrigin read = ProjectFile.Read(ProjectFile.Write(Framed())).Transcription!;
        Assert.Equal(Full(), read.Bars!.Reference);
        Assert.Equal(new GridHint(new TimeSignature(3, 4), 66) { Pickup = 2 }, read.Entered);
    }

    /// <summary>A frame without its optional fields: no Notes of the piece, no fingerprint, nothing transposed, entered, keyed or grey, and only a tempo entered.</summary>
    [Fact]
    public void A_frame_without_its_optional_fields_leaves_them_out()
    {
        var bare = new GridReference("Other piece", [new Anchor(new Tick(0), 0)], [new GridBarNumber(1)]) { MatchedPercent = 40 };

        JsonObject notes = Working(ProjectFile.Write(Heard(bare, new GridHint(null, 72))));

        Assert.Equal("""{"name":"Other piece","anchors":[[0,0]],"numbers":[1],"matched":40}""", notes["frameReference"]!.ToJsonString());
        Assert.Equal("""{"quarterNotesPerMinute":72}""", notes["frameEntered"]!.ToJsonString());
        Assert.Equal(bare, ProjectFile.Read(ProjectFile.Write(Heard(bare, new GridHint(null, 72)))).Transcription!.Bars!.Reference);
    }

    /// <summary>
    /// The frame stands on the Notes entry, never inside "transcription", and after every field builds 1.6 and 1.7 read:
    /// they keep a Notes' unknown fields only at its top level and write them back last, so a file of version 20 they
    /// write again, or answer to project.pulled, keeps its frame byte for byte (review of з-5, round 1).
    /// </summary>
    [Fact]
    public void The_frame_is_on_the_Notes_entry_after_the_fields_earlier_builds_read()
    {
        JsonObject notes = Working(ProjectFile.Write(Framed()));
        List<string> fields = [.. notes.Select(field => field.Key)];

        Assert.Equal(["frameReference", "frameEntered"], fields.Where(field => !s_knownBefore20.Contains(field)));
        Assert.Equal(["frameReference", "frameEntered"], fields.TakeLast(2));
        Assert.Equal(["bars"], notes["transcription"]!.AsObject().Select(field => field.Key));
    }

    /// <summary>Notes heard without a frame or anything entered write neither field, as a file of version 19.</summary>
    [Fact]
    public void Notes_heard_without_a_frame_write_none()
    {
        JsonObject notes = Working(ProjectFile.Write(Heard(Full(), null) with { Transcription = new TranscriptionOrigin("transkun 2") }));

        Assert.DoesNotContain(notes, field => field.Key.StartsWith("frame", StringComparison.Ordinal));
    }

    /// <summary>What the file cannot hold is damage, named by the field that holds it.</summary>
    [Theory]
    [InlineData("""{"transcription": {"bars": null}}""", "frameReference")]
    [InlineData("""{"transcription": "-", "frameEntered": "-"}""", "frameReference")]
    [InlineData("""{"transcription": "-", "frameReference": "-"}""", "frameEntered")]
    [InlineData("""{"frameReference": "n_2"}""", "frameReference")]
    [InlineData("""{"frameReference": {"anchors": null}}""", "anchors")]
    [InlineData("""{"frameReference": {"anchors": [[-1, 0]]}}""", "frameReference")]
    [InlineData("""{"frameReference": {"anchors": [[0]]}}""", "frameReference")]
    [InlineData("""{"frameReference": {"numbers": ["12"]}}""", "frameReference")]
    [InlineData("""{"frameReference": {"numbers": [-1]}}""", "frameReference")]
    [InlineData("""{"frameReference": {"numbers": [[12]]}}""", "frameReference")]
    [InlineData("""{"frameReference": {"numbers": [[12, 0]]}}""", "frameReference")]
    [InlineData("""{"frameReference": {"name": ""}}""", "name")]
    [InlineData("""{"frameReference": {"matched": 87.5}}""", "matched")]
    [InlineData("""{"frameReference": {"barsEntered": 1}}""", "barsEntered")]
    [InlineData("""{"frameReference": {"keys": [{"at": 0}]}}""", "fifths")]
    [InlineData("""{"frameReference": {"places": {"beat": 480}}}""", "frameReference")]
    [InlineData("""{"frameReference": {"places": [{"beat": 480, "shift": 0, "offsets": [0], "shortest": 0}]}}""", "frameReference")]
    [InlineData("""{"frameReference": {"places": [{"beat": 480, "shift": 0, "offsets": ["0"], "shortest": 240}]}}""", "frameReference")]
    [InlineData("""{"frameReference": {"places": [7]}}""", "frameReference")]
    [InlineData("""{"frameReference": {"overtones": [7]}}""", "frameReference")]
    [InlineData("""{"frameReference": {"overtones": "n7"}}""", "frameReference")]
    [InlineData("""{"frameEntered": [66]}""", "frameEntered")]
    [InlineData("""{"frameEntered": {"signature": "5/4"}}""", "frameEntered")]
    [InlineData("""{"frameEntered": {"signature": "three"}}""", "frameEntered")]
    [InlineData("""{"frameEntered": {"quarterNotesPerMinute": 0}}""", "frameEntered")]
    [InlineData("""{"frameEntered": {"quarterNotesPerMinute": -66}}""", "frameEntered")]
    [InlineData("""{"frameEntered": {"pickup": -1}}""", "frameEntered")]
    public void A_frame_the_file_cannot_hold_makes_it_damaged(string change, string what)
    {
        JsonObject file = JsonNode.Parse(ProjectFile.Write(Framed()))!.AsObject();
        Merge(file["notes"]![0]!.AsObject(), JsonNode.Parse(change)!.AsObject());

        ProjectFileException refused = Assert.Throws<ProjectFileException>(() => Read(file));

        Assert.Equal($"This project file is damaged: its {what} cannot be read.", refused.Message);
    }

    /// <summary>Puts each field of <paramref name="change"/> into <paramref name="into"/>, into its objects field by field; <see cref="Removed"/> removes a field.</summary>
    private static void Merge(JsonObject into, JsonObject change)
    {
        foreach ((string name, JsonNode? value) in change.ToList())
        {
            if (value is JsonObject inner && into[name] is JsonObject existing)
            {
                Merge(existing, inner);
            }
            else if (value?.GetValueKind() == JsonValueKind.String && value.GetValue<string>() == Removed)
            {
                into.Remove(name);
            }
            else
            {
                into[name] = value?.DeepClone();
            }
        }
    }

    /// <summary>The frame is how the notes heard were written, as their bars: what an import brought, for the merge (0026 S8).</summary>
    [Fact]
    public void The_frame_is_import_for_the_sync()
    {
        Assert.Equal(FieldClass.Import, ProjectSync.Fields["notes.frameReference"]);
        Assert.Equal(FieldClass.Import, ProjectSync.Fields["notes.frameEntered"]);
    }
}