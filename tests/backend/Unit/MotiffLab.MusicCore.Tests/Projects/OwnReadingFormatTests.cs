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
    public void A_list_with_nothing_in_it_is_left_out()
    {
        static string Written(OwnReading own) => Node(ProjectFile.Write(Worked() with { OwnReading = own }))["workspace"]!["ownReading"]!.ToJsonString();

        Assert.Equal("""{"keys":[{"from":0,"fifths":0,"mode":"Minor"}]}""", Written(OwnReading.None.InKey(new MusicalKey(0, KeyMode.Minor))));
        Assert.Equal("""{"sections":[{"onset":0,"duration":1920}]}""", Written(OwnReading.None.WithSection(Section(0, Bar))));
        Assert.StartsWith("""{"chords":[{"onset":0,""", Written(OwnReading.None.WithChord(Chord(0, Bar, 'E'))), StringComparison.Ordinal);
        Assert.DoesNotContain("keys", Written(OwnReading.None.WithChord(Chord(0, Bar, 'E'))), StringComparison.Ordinal);
    }

    [Fact]
    public void What_a_later_build_wrote_in_it_is_kept_and_written_back()
    {
        const string own = """{"chords":[{"onset":0,"duration":960,"step":0,"alter":0,"quality":"Major","at":"2026-12-23T09:00:00.0000000+00:00"},{"onset":960,"duration":960,"step":0,"alter":0,"quality":"Major9","at":"2026-12-23T09:00:00.0000000+00:00"}],"keys":[{"from":0,"fifths":0,"mode":"Dorian"}],"pedal":[1]}""";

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
        byte[] later = With("""{"chords":[{"onset":0,"duration":960,"step":0,"alter":0,"quality":"Major","at":"2026-12-23T09:00:00.0000000+00:00"}]}""", 27);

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

    [Fact]
    public void A_place_whose_bar_the_new_notes_have_not_never_takes_the_room_of_one_whose_bar_they_have()
    {
        // Bars 2 and 3 are not in the other notes; what is on bar 2 comes to lie on the music of bar 4, which has its own.
        Project project = FollowedWorkTests.Piece("C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5 | G4 G4 A4 A4", "C4 C4 C4 C4 | G4 G4 A4 A4") with
        {
            OwnReading = OwnReading.Of(
                [Chord(Bar, 2 * Bar, 'D'), Chord(3 * Bar, 4 * Bar, 'F')],
                [new OwnKey(new Tick(Bar), new MusicalKey(0, KeyMode.Minor)), new OwnKey(new Tick(3 * Bar), new MusicalKey(-1, KeyMode.Major))],
                [Section(Bar, 2 * Bar, "Two"), Section(3 * Bar, 4 * Bar, "Four")]),
        };

        Project swapped = project.MakeWorking("n_2", out FollowedWork? followed);

        Assert.Equal(
            OwnReading.Of([Chord(Bar, 2 * Bar, 'F')], [new OwnKey(new Tick(Bar), new MusicalKey(-1, KeyMode.Major))], [Section(Bar, 2 * Bar, "Four")]),
            swapped.OwnReading);
        Assert.Equal((0, 3), (followed!.Near, followed.Gone));
        Assert.Equal("no room for your chords, keys and sections: 3", followed.Text(Words.English));
        Assert.Equal("без места остались ваши аккорды, тональности и разделы: 3", followed.Text(Words.Russian));
    }

    [Fact]
    public void A_place_whose_bar_the_new_notes_have_not_keeps_the_room_left_by_the_music_before_it_and_is_told()
    {
        Project project = FollowedWorkTests.Piece("C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5 | G4 G4 A4 A4", "C4 C4 C4 C4 | G4 G4 A4 A4") with
        {
            OwnReading = OwnReading.Of([Chord(Bar, 2 * Bar, 'D'), Chord(3 * Bar, (3 * Bar) + 960, 'F')], [new OwnKey(new Tick(Bar), new MusicalKey(0, KeyMode.Minor))], []),
        };

        Project swapped = project.MakeWorking("n_2", out FollowedWork? followed);

        Assert.Equal(
            OwnReading.Of([Chord(Bar, Bar + 960, 'F'), Chord(Bar + 960, 2 * Bar, 'D')], [new OwnKey(new Tick(Bar), new MusicalKey(0, KeyMode.Minor))], []),
            swapped.OwnReading);
        Assert.Equal((2, 0), (followed!.Near, followed.Gone));
        Assert.Equal([2], followed.NearBars);
        Assert.Equal("в тактах без пары оставлено рядом: 2 (такт 2)", followed.Text(Words.Russian));
    }

    [Fact]
    public void A_place_of_several_bars_lies_over_those_of_them_the_new_notes_have()
    {
        // Of A's bars 2 to 4 none is there, of B's bars 5 and 6 the first: that bar is B's, and nothing lies past it.
        Project project = FollowedWorkTests.Piece("C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5 | F4 E4 D4 B3 | G4 G4 A4 A4 | E5 D5 C5 B4", "C4 C4 C4 C4 | G4 G4 A4 A4") with
        {
            OwnReading = OwnReading.Of(
                [Chord(Bar, 4 * Bar, 'D'), Chord(4 * Bar, 6 * Bar, 'F')], [], [Section(Bar, 4 * Bar, "A"), Section(4 * Bar, 6 * Bar, "B")]),
        };

        Project swapped = project.MakeWorking("n_2", out FollowedWork? followed);

        Assert.Equal(OwnReading.Of([Chord(Bar, 2 * Bar, 'F')], [], [Section(Bar, 2 * Bar, "B")]), swapped.OwnReading);
        Assert.Equal((2, 2), (followed!.Near, followed.Gone));

        // The last bar of each half is not there: the halves meet where their music does, and neither runs past the end.
        project = FollowedWorkTests.Piece(
            "C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5 | F4 E4 D4 B3 | G4 G4 A4 A4 | E5 D5 C5 B4 | A3 B3 C4 D4 | F5 F5 E5 E5",
            "C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5 | G4 G4 A4 A4 | E5 D5 C5 B4 | A3 B3 C4 D4") with
        {
            OwnReading = OwnReading.Of([], [], [Section(0, 4 * Bar, "A"), Section(4 * Bar, 8 * Bar, "B")]),
        };

        swapped = project.MakeWorking("n_2", out followed);

        Assert.Equal([Section(0, 3 * Bar, "A"), Section(3 * Bar, 6 * Bar, "B")], swapped.OwnReading.Sections);
        Assert.Equal((2, 0), (followed!.Near, followed.Gone));
    }

    [Fact]
    public void A_key_whose_first_bar_the_new_notes_have_not_holds_from_the_next_of_its_bars_they_have()
    {
        var minor = new OwnKey(Tick.Zero, new MusicalKey(0, KeyMode.Minor));
        var major = new MusicalKey(0, KeyMode.Major);
        Project project = FollowedWorkTests.Piece("C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5 | G4 G4 A4 A4", "B4 C5 D5 E5 | G4 G4 A4 A4") with
        {
            OwnReading = OwnReading.Of([], [minor, new OwnKey(new Tick(Bar), major)], []),
        };

        // Bar 1 went with the minor key, so the piece starts in the other.
        Assert.Equal([new OwnKey(Tick.Zero, major)], project.MakeWorking("n_2", out FollowedWork? followed).OwnReading.Keys);
        Assert.Equal((1, 1), (followed!.Near, followed.Gone));
    }

    [Fact]
    public void What_is_set_on_an_ending_the_new_notes_have_not_waits_past_their_end_and_comes_back()
    {
        Project project = FollowedWorkTests.Piece(
            "C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5 | F4 E4 D4 B3 | G4 G4 A4 A4 | E5 D5 C5 B4", "C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5") with
        {
            OwnReading = OwnReading.Of(
                [Chord(4 * Bar, 5 * Bar, 'D')], [new OwnKey(new Tick(3 * Bar), new MusicalKey(0, KeyMode.Minor))], [Section(3 * Bar, 6 * Bar, "Coda")]),
        };

        Project swapped = project.MakeWorking("n_2", out FollowedWork? followed);

        Assert.Equal((3, 0), (followed!.Near, followed.Gone));
        Assert.All(swapped.OwnReading.Sections, static section => Assert.True(section.Span.Onset.Value >= 3 * Bar));
        Assert.Equal(project.OwnReading, swapped.MakeWorking("n_1", out _).OwnReading);
    }

    [Fact]
    public void The_whole_pieces_key_stays_at_its_start_unless_the_music_of_another_key_now_starts_it()
    {
        var minor = new MusicalKey(0, KeyMode.Minor);
        var major = new MusicalKey(0, KeyMode.Major);
        Project project = FollowedWorkTests.Piece("C4 C4 C4 C4 | E4 F4 G4 A4 | B4 C5 D5 E5", "E4 F4 G4 A4 | B4 C5 D5 E5") with
        {
            OwnReading = OwnReading.Of([], [new OwnKey(Tick.Zero, minor), new OwnKey(new Tick(Bar), major)], []),
        };

        Project swapped = project.MakeWorking("n_2", out FollowedWork? followed);

        Assert.Equal([new OwnKey(Tick.Zero, major)], swapped.OwnReading.Keys);
        Assert.Equal((0, 1), (followed!.Near, followed.Gone));
    }
}