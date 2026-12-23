using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Analysis.OwnReadingTests;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The musician's own reading in the project file (version 26, decision record 0046): "ownReading" of the workspace as it
/// is written and read back, left out while the musician has set nothing so every earlier file stays as it was, what a
/// later build wrote in it kept, what makes the file damaged, and the reading following the music into other working notes.
/// </summary>
public class OwnReadingFormatTests
{
    private const string Golden = "v26-own-reading.motiff.json";

    private const int Bar = 4 * 480;

    private static readonly OwnReading s_own = OwnReading.Of(
        [Chord(2880, 5760, 'E'), new OwnChord(Span(7200, 8640), new SpelledName(6, -1), ChordQuality.HalfDiminished7, new DateTimeOffset(2026, 12, 23, 10, 0, 0, TimeSpan.Zero))],
        [new OwnKey(Tick.Zero, new MusicalKey(0, KeyMode.Minor)), new OwnKey(new Tick(5760), new MusicalKey(-1, KeyMode.Major))],
        [Section(0, 5760, "Тема"), Section(6240, 8640)]);

    private static Project Worked() => ProjectFile.Read(GoldenFiles.Kept("v26-worked.motiff.json"));

    private static JsonObject Node(byte[] file) => JsonNode.Parse(file)!.AsObject();

    private static byte[] With(string own, int version = 26)
    {
        JsonObject file = Node(ProjectFile.Write(Worked()));
        file["version"] = version;
        file["workspace"]!["ownReading"] = JsonNode.Parse(own);
        return Encoding.UTF8.GetBytes(file.ToJsonString());
    }

    [Fact]
    public void The_file_written_is_the_golden_and_reads_back_as_the_same_reading()
    {
        byte[] written = ProjectFile.Write(Worked() with { OwnReading = s_own });

        GoldenFiles.AssertIs(Golden, written);
        Assert.Equal(s_own, ProjectFile.Read(written).OwnReading);
        Assert.Equal(written, ProjectFile.Write(ProjectFile.Read(written)));
        Assert.Equal((26, 25), (Node(written)["version"]!.GetValue<int>(), Node(written)["minReader"]!.GetValue<int>()));
        Assert.Equal(
            """{"chords":[{"onset":2880,"duration":2880,"step":2,"alter":0,"quality":"Major","at":"2026-12-23T09:00:00.0000000+00:00"},{"onset":7200,"duration":1440,"step":6,"alter":-1,"quality":"HalfDiminished7","at":"2026-12-23T10:00:00.0000000+00:00"}],"keys":[{"from":0,"fifths":0,"mode":"Minor"},{"from":5760,"fifths":-1,"mode":"Major"}],"sections":[{"onset":0,"duration":5760,"name":"Тема"},{"onset":6240,"duration":2400}]}""",
            Node(written)["workspace"]!["ownReading"]!.ToJsonString(new() { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
    }

    [Fact]
    public void A_piece_read_as_the_app_reads_it_writes_no_own_reading_so_its_file_is_as_it_was()
    {
        byte[] kept = GoldenFiles.Kept("v26-worked.motiff.json");

        Assert.True(ProjectFile.Read(kept).OwnReading.IsEmpty);
        Assert.Null(Node(kept)["workspace"]!["ownReading"]);
        Project cleared = ProjectFile.Read(ProjectFile.Write(Worked() with { OwnReading = s_own })) with { OwnReading = OwnReading.None };
        Assert.Equal(GoldenFiles.Text(kept), GoldenFiles.Text(ProjectFile.Write(cleared)));
        Assert.True(ProjectFile.Read(GoldenFiles.Kept("v25-worked.motiff.json")).OwnReading.IsEmpty);
    }

    [Fact]
    public void What_a_later_build_wrote_in_it_is_kept_and_written_back()
    {
        const string own = """{"chords":[{"onset":0,"duration":960,"step":0,"alter":0,"quality":"Major","at":"2026-12-23T09:00:00.0000000+00:00"},{"onset":960,"duration":960,"step":0,"alter":0,"quality":"Major9","at":"2026-12-23T09:00:00.0000000+00:00"}],"keys":[{"from":0,"fifths":0,"mode":"Dorian"}],"sections":[],"pedal":[1]}""";

        Project read = ProjectFile.Read(With(own));

        Assert.Equal("C", Assert.Single(read.OwnReading.Chords).Symbol);
        Assert.Empty(read.OwnReading.Keys);
        Assert.True(JsonNode.DeepEquals(JsonNode.Parse(own), Node(ProjectFile.Write(read))["workspace"]!["ownReading"]));
        // With the musician's own set aside, what this build does not read stays in the file.
        JsonNode left = Node(ProjectFile.Write(read with { OwnReading = OwnReading.None }))["workspace"]!["ownReading"]!;
        Assert.Equal(("Major9", "Dorian", 1), (left["chords"]![0]!["quality"]!.GetValue<string>(), left["keys"]![0]!["mode"]!.GetValue<string>(), left["pedal"]!.AsArray().Count));
    }

    [Fact]
    public void A_later_builds_file_opens_read_only_with_the_reading_and_is_written_back_as_it_was()
    {
        byte[] later = With("""{"chords":[{"onset":0,"duration":960,"step":0,"alter":0,"quality":"Major","at":"2026-12-23T09:00:00.0000000+00:00"}],"keys":[],"sections":[]}""", 27);

        Project read = ProjectFile.Read(later);

        Assert.True(read.IsReadOnly);
        Assert.Single(read.OwnReading.Chords);
        Assert.True(JsonNode.DeepEquals(Node(later), Node(ProjectFile.Write(read))));
    }

    [Theory]
    [InlineData("""[]""")]
    [InlineData("""{"chords":{}}""")]
    [InlineData("""{"chords":["E"]}""")]
    [InlineData("""{"chords":[{"onset":0,"duration":0,"step":2,"alter":0,"quality":"Major","at":"2026-12-23T09:00:00.0000000+00:00"}]}""")]
    [InlineData("""{"chords":[{"onset":0,"duration":960,"step":7,"alter":0,"quality":"Major","at":"2026-12-23T09:00:00.0000000+00:00"}]}""")]
    [InlineData("""{"chords":[{"onset":0,"duration":960,"step":2,"alter":2,"quality":"Major","at":"2026-12-23T09:00:00.0000000+00:00"}]}""")]
    [InlineData("""{"chords":[{"onset":0,"duration":960,"step":2,"alter":0,"quality":"Major"}]}""")]
    [InlineData("""{"keys":[{"from":-1,"fifths":0,"mode":"Minor"}]}""")]
    [InlineData("""{"keys":[{"from":0,"fifths":8,"mode":"Minor"}]}""")]
    [InlineData("""{"keys":[7]}""")]
    [InlineData("""{"sections":[{"onset":-1,"duration":960}]}""")]
    [InlineData("""{"sections":[{"onset":0,"duration":960,"name":"  "}]}""")]
    [InlineData("""{"sections":[{"onset":0,"duration":960,"name":7}]}""")]
    public void A_reading_that_is_none_is_damage(string own)
    {
        Assert.Throws<ProjectFileException>(() => ProjectFile.Read(With(own)));
    }

    [Fact]
    public void The_copy_saved_online_carries_the_reading()
    {
        Project online = (Worked() with { OwnReading = s_own }).ForOnline()!;

        Assert.Equal(s_own, ProjectFile.Read(ProjectFile.Write(online)).OwnReading);
    }

    [Fact]
    public void The_reading_moves_with_its_bars_into_other_notes_and_back()
    {
        Project project = FollowedWorkTests.Piece("E4 F4 G4 A4 | B4 C5 D5 E5", "C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5") with
        {
            OwnReading = OwnReading.Of(
                [Chord(Bar, 2 * Bar, 'E')],
                [new OwnKey(Tick.Zero, new MusicalKey(0, KeyMode.Minor)), new OwnKey(new Tick(Bar), new MusicalKey(0, KeyMode.Major))],
                [Section(480, 2 * Bar, "Тема")]),
        };

        Project swapped = project.MakeWorking("n_2", out _);

        // The key of the whole piece stays the whole piece's.
        Assert.Equal(
            OwnReading.Of(
                [Chord(2 * Bar, 3 * Bar, 'E')],
                [new OwnKey(Tick.Zero, new MusicalKey(0, KeyMode.Minor)), new OwnKey(new Tick(2 * Bar), new MusicalKey(0, KeyMode.Major))],
                [Section(Bar + 480, 3 * Bar, "Тема")]),
            swapped.OwnReading);
        Assert.Equal(project.OwnReading, swapped.MakeWorking("n_1", out _).OwnReading);
    }
}
