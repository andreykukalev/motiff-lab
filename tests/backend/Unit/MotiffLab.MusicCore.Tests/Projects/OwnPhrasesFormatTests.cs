using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The musician's own phrases in the project file (version 25, decision record 0043): what is written and read back, a
/// file of versions 5 to 24 read into them (the boundaries the musician set or moved are their phrases, the found ones
/// are gone) with what it held kept for a way back, and what makes the file damaged.
/// </summary>
public class OwnPhrasesFormatTests
{
    private const string Golden = "v28-phrases.motiff.json";

    /// <summary>The worked piece as version 24 saved it, the musician having changed no boundary.</summary>
    private const string Earlier = "v24-worked.motiff.json";

    private static readonly OwnPhrases s_phrases = OwnPhrases.Of(
        OwnPhrases.InRow([new Tick(2880), new Tick(5760), new Tick(10560)]),
        [new Tick(1440), new Tick(4320)],
        [new PhraseName(Tick.Zero, "Вопрос"), new PhraseName(new Tick(2880), "Ответ")],
        [new PhraseName(new Tick(4320), "повтор")],
        new Tick(4320));

    private static Project Worked() => ProjectFile.Read(GoldenFiles.Kept("v28-worked.motiff.json"));

    private static JsonObject Node(byte[] file) => JsonNode.Parse(file)!.AsObject();

    private static byte[] Bytes(JsonNode file) => Encoding.UTF8.GetBytes(file.ToJsonString());

    /// <summary>The earlier file with <paramref name="phrases"/> as its workspace's phrases.</summary>
    private static JsonObject EarlierWith(string phrases)
    {
        JsonObject file = Node(GoldenFiles.Kept(Earlier));
        file["workspace"]!["phrases"] = JsonNode.Parse(phrases);
        return file;
    }

    /// <summary>The file of this version with <paramref name="value"/> as <paramref name="field"/> of its phrases.</summary>
    private static byte[] With(string field, string value)
    {
        JsonObject file = Node(ProjectFile.Write(Worked() with { Phrases = s_phrases }));
        file["workspace"]!["phrases"]![field] = JsonNode.Parse(value);
        return Bytes(file);
    }

    [Fact]
    public void The_file_written_is_the_golden_and_reads_back_as_the_same_phrases_parts_names_and_place()
    {
        byte[] written = ProjectFile.Write(Worked() with { Phrases = s_phrases });

        GoldenFiles.AssertIs(Golden, written, ["v25-phrases.motiff.json", "v26-phrases.motiff.json", "v27-phrases.motiff.json"]);
        Project read = ProjectFile.Read(written);
        Assert.Equal(s_phrases, read.Phrases);
        Assert.Null(read.PhrasesBefore25);
        Assert.Equal(written, ProjectFile.Write(read));
        Assert.Equal(
            """{"spans":[{"onset":0,"duration":2880},{"onset":2880,"duration":2880},{"onset":5760,"duration":4800}],"cuts":[1440,4320],"names":[{"at":0,"name":"Вопрос"},{"at":2880,"name":"Ответ"}],"partNames":[{"at":4320,"name":"повтор"}],"remembered":4320}""",
            Node(written)["workspace"]!["phrases"]!.ToJsonString(new() { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
    }

    /// <summary>
    /// Andrei's answer 2 of 22.12: the file tells a last phrase that runs to the piece's end ("toEnd": true) from a piece
    /// unmarked after the last boundary (no "toEnd"), and each reads back as it was written.
    /// </summary>
    [Fact]
    public void The_file_tells_a_phrase_to_the_end_of_the_piece_from_an_unmarked_rest()
    {
        OwnPhrases closed = OwnPhrases.Of(s_phrases.Spans, s_phrases.Cuts, s_phrases.Names, s_phrases.PartNames, s_phrases.Remembered, toEnd: true);

        byte[] unmarked = ProjectFile.Write(Worked() with { Phrases = s_phrases });
        byte[] toEnd = ProjectFile.Write(Worked() with { Phrases = closed });

        Assert.Null(Node(unmarked)["workspace"]!["phrases"]!["toEnd"]);
        Assert.True(Node(toEnd)["workspace"]!["phrases"]!["toEnd"]!.GetValue<bool>());
        Assert.False(ProjectFile.Read(unmarked).Phrases.ToEnd);
        Assert.Equal(closed, ProjectFile.Read(toEnd).Phrases);
        Assert.NotEqual(s_phrases, ProjectFile.Read(toEnd).Phrases);
        Assert.Equal(toEnd, ProjectFile.Write(ProjectFile.Read(toEnd)));
        Assert.False(ProjectFile.Read(With("toEnd", "false")).Phrases.ToEnd);
    }

    /// <summary>
    /// "toEnd" merges as one value beside the boundaries: a last phrase closed on one device is closed after the merge,
    /// whichever copy won, and one opened again on a device since the copy both agreed on is open.
    /// </summary>
    [Fact]
    public void A_last_phrase_closed_on_one_device_is_closed_after_the_merge_and_opened_again_it_is_open()
    {
        static Project With(Project project, Func<OwnPhrases, OwnPhrases> change) => project with { Phrases = change(project.Phrases) };
        static Project Merged(Project winner, Project loser, Project @base) => Assert.IsType<MergedProject>(ProjectMerge.Merged(winner, loser, @base)).Project;
        var end = new Tick(7680);
        Project @base = With(Worked(), static phrases => phrases.StartAt(new Tick(1920)));
        Project closed = With(@base, phrases => phrases.StartAt(end).In(end));
        Project divided = With(@base, static phrases => phrases.Split(new Tick(960)));

        Project merged = Merged(closed, divided, @base);
        Assert.True(merged.Phrases.ToEnd);
        Assert.Equal([1920, 7680], merged.Phrases.Ends.Select(static tick => tick.Value));
        Assert.Equal([960], merged.Phrases.Cuts.Select(static tick => tick.Value));
        Assert.True(Merged(divided, closed, @base).Phrases.ToEnd);

        Project opened = With(merged, phrases => phrases.Remove(end));
        Project named = With(merged, static phrases => phrases.Named(Tick.Zero, part: false, "Вопрос"));
        OwnPhrases after = Merged(named, opened, merged).Phrases;
        Assert.False(after.ToEnd);
        Assert.Equal([1920], after.Ends.Select(static tick => tick.Value));
        Assert.Equal("Вопрос", after.Phrases[0].Name);
    }

    [Fact]
    public void A_piece_with_no_phrases_writes_the_four_empty_lists_and_no_place_or_copy()
    {
        JsonNode phrases = Node(ProjectFile.Write(Worked()))["workspace"]!["phrases"]!;

        Assert.True(JsonNode.DeepEquals(JsonNode.Parse(GoldenFiles.NoPhrases), phrases), phrases.ToJsonString());
        Assert.True(Worked().Phrases.IsEmpty);
    }

    [Fact]
    public void An_earlier_file_whose_boundaries_the_musician_never_changed_reads_with_no_phrases_and_keeps_no_copy()
    {
        Project read = ProjectFile.Read(GoldenFiles.Kept(Earlier));

        Assert.True(read.Phrases.IsEmpty);
        Assert.Null(read.PhrasesBefore25);
        Assert.Equal(24, Node(GoldenFiles.Kept(Earlier))["version"]!.GetValue<int>());
    }

    /// <summary>
    /// The migration: a boundary the musician set ("added") is a phrase boundary of their own, and so is one they moved,
    /// which the earlier versions kept as the found one taken away ("removed") and the new one set; the found boundaries,
    /// and so the ones taken away, are gone.
    /// </summary>
    [Fact]
    public void An_earlier_files_boundaries_set_or_moved_by_the_musician_become_their_phrases_and_the_found_ones_are_gone()
    {
        // Set at 1920; the found 2880 moved to 3000 (taken away and set); the found 7680 only taken away.
        const string Phrases = """{"added":[1920,3000],"removed":[2880,7680],"short":{"added":[],"removed":[]},"sentences":{"added":[],"removed":[]}}""";

        Project read = ProjectFile.Read(Bytes(EarlierWith(Phrases)));

        Assert.Equal(OwnPhrases.Of(OwnPhrases.InRow([new Tick(1920), new Tick(3000)]), [], [], [], null), read.Phrases);
        // The earlier versions' last found phrase ran to the piece's end by itself: the musician never closed it, so after
        // their last boundary the piece is unmarked.
        Assert.False(read.Phrases.ToEnd);
        Assert.Equal([(1, 0L, 1920L), (2, 1920L, 3000L)], read.Phrases.Phrases.Select(static phrase => (phrase.Number, phrase.Span.Onset.Value, phrase.Span.End.Value)));
    }

    [Fact]
    public void An_earlier_files_sentence_ends_are_phrase_boundaries_and_its_short_cuts_inside_them_are_parts()
    {
        // A sentence ended at 7680; short cuts at 960 (inside the first phrase), 1920 (a phrase boundary already) and 9000 (past the last phrase).
        const string Phrases = """{"added":[1920],"removed":[],"short":{"added":[960,1920,9000],"removed":[480]},"sentences":{"added":[7680],"removed":[3840]}}""";

        Project read = ProjectFile.Read(Bytes(EarlierWith(Phrases)));

        Assert.Equal(OwnPhrases.Of(OwnPhrases.InRow([new Tick(1920), new Tick(7680)]), [new Tick(960)], [], [], null), read.Phrases);
        Assert.Equal([2, 0], read.Phrases.Phrases.Select(static phrase => phrase.Parts.Count));
    }

    /// <summary>The way back: what the earlier file held of its phrases is kept as it was, and written again with every save.</summary>
    [Fact]
    public void What_an_earlier_file_held_is_kept_beside_the_phrases_as_it_was_and_survives_every_save()
    {
        const string Phrases = """{"added":[1920,3000],"removed":[2880],"short":{"added":[960],"removed":[]},"sentences":{"added":[],"removed":[3840]}}""";

        Project read = ProjectFile.Read(Bytes(EarlierWith(Phrases)));
        byte[] written = ProjectFile.Write(read);

        JsonNode kept = Node(written)["workspace"]!["phrases"]!["before25"]!;
        Assert.True(JsonNode.DeepEquals(JsonNode.Parse(Phrases), kept["phrases"]), kept.ToJsonString());
        Assert.Equal("""{"observations":{},"resumePoints":{}}""", kept["anchored"]!.ToJsonString());
        // Saved, opened, edited and saved again, the copy is the same.
        Project again = ProjectFile.Read(written) with { Phrases = ProjectFile.Read(written).Phrases.StartAt(new Tick(5760)) };
        Assert.True(JsonNode.DeepEquals(kept, Node(ProjectFile.Write(again))["workspace"]!["phrases"]!["before25"]));
        Assert.Equal(written, ProjectFile.Write(ProjectFile.Read(written)));
    }

    /// <summary>
    /// The phrase anchors of versions 18 to 24 (#318) go with the found phrases: an idea and a resume point keep their own
    /// passage, and the anchor each named is kept in the copy with the anchors themselves.
    /// </summary>
    [Fact]
    public void An_earlier_files_phrase_anchors_are_gone_from_the_ideas_and_kept_in_the_copy()
    {
        byte[] earlier = GoldenFiles.Kept("v24-anchors.motiff.json");
        JsonObject before = Node(earlier)["workspace"]!.AsObject();
        (string Id, string Anchor)[] named = [.. before["observations"]!.AsArray().Where(static idea => idea!["anchor"] is not null).Select(static idea => (idea!["id"]!.GetValue<string>(), idea["anchor"]!.GetValue<string>()))];
        Assert.NotEmpty(named);

        Project read = ProjectFile.Read(earlier);
        byte[] written = ProjectFile.Write(read);

        GoldenFiles.AssertIs("v28-anchors.motiff.json", written, ["v25-anchors.motiff.json", "v26-anchors.motiff.json", "v27-anchors.motiff.json"]);
        JsonObject after = Node(written)["workspace"]!.AsObject();
        Assert.True(read.Phrases.IsEmpty);
        Assert.All(after["observations"]!.AsArray(), static idea => Assert.Null(idea!["anchor"]));
        Assert.Equal(before["observations"]!.AsArray().Select(static idea => idea!["phrase"]!.ToJsonString()), after["observations"]!.AsArray().Select(static idea => idea!["phrase"]!.ToJsonString()));
        Assert.All(after["resumePoints"]!.AsArray(), static point => Assert.Null(point!["anchor"]));
        JsonNode kept = after["phrases"]!["before25"]!;
        Assert.True(JsonNode.DeepEquals(before["phrases"], kept["phrases"]));
        Assert.Equal(named, kept["anchored"]!["observations"]!.AsObject().Select(static entry => (entry.Key, entry.Value!.GetValue<string>())));
    }

    /// <summary>What a merge of two copies can leave is kept as it is and read as nothing: a part's boundary outside every phrase, a name where nothing starts.</summary>
    [Fact]
    public void A_boundary_and_a_name_no_phrase_holds_are_written_back_as_they_were_and_read_as_nothing()
    {
        JsonObject file = Node(ProjectFile.Write(Worked() with { Phrases = s_phrases }));
        JsonObject phrases = file["workspace"]!["phrases"]!.AsObject();
        phrases["cuts"] = JsonNode.Parse("[1440,4320,20000]");
        phrases["partNames"] = JsonNode.Parse("""[{"at":777,"name":"нигде"},{"at":4320,"name":"повтор"}]""");

        Project read = ProjectFile.Read(Bytes(file));

        Assert.True(JsonNode.DeepEquals(file, Node(ProjectFile.Write(read))));
        Assert.Equal(s_phrases.Phrases.Select(static phrase => phrase.Parts.Count), read.Phrases.Phrases.Select(static phrase => phrase.Parts.Count));
    }

    [Theory]
    [InlineData("cuts", "[\"1440\"]")]
    [InlineData("cuts", "[-1]")]
    [InlineData("names", "[{\"at\":0}]")]
    [InlineData("names", "[{\"at\":0,\"name\":\"a\"},{\"at\":0,\"name\":\"b\"}]")]
    [InlineData("partNames", "[7]")]
    [InlineData("remembered", "-1")]
    [InlineData("remembered", "\"here\"")]
    [InlineData("before25", "[]")]
    [InlineData("toEnd", "1")]
    public void Phrases_this_version_cannot_read_are_damage(string field, string value)
    {
        ProjectFileException refused = Assert.Throws<ProjectFileException>(() => ProjectFile.Read(With(field, value)));

        Assert.StartsWith("This project file is damaged", refused.Message);
    }

    [Theory]
    [InlineData("""{"added":[3840,1920],"removed":[],"short":{"added":[],"removed":[]},"sentences":{"added":[],"removed":[]}}""")]
    [InlineData("""{"added":[0],"removed":[],"short":{"added":[],"removed":[]},"sentences":{"added":[],"removed":[]}}""")]
    [InlineData("""{"added":[],"short":{"added":[],"removed":[]},"sentences":{"added":[],"removed":[]}}""")]
    [InlineData("""{"added":[],"removed":[],"short":{"added":["x"],"removed":[]},"sentences":{"added":[],"removed":[]}}""")]
    public void An_earlier_files_boundaries_that_its_version_could_not_have_written_are_still_damage(string phrases)
    {
        ProjectFileException refused = Assert.Throws<ProjectFileException>(() => ProjectFile.Read(Bytes(EarlierWith(phrases))));

        Assert.StartsWith("This project file is damaged", refused.Message);
    }

    /// <summary>A file of this version in the phrases of version 24 is no file a build wrote: damaged, not read as having none.</summary>
    [Fact]
    public void The_phrases_of_version_24_in_a_file_of_this_version_are_damage()
    {
        JsonObject file = EarlierWith(GoldenFiles.NoPhraseEdits);
        file["version"] = ProjectFile.Version;
        file["minReader"] = ProjectFile.MinReader;

        Assert.Throws<ProjectFileException>(() => ProjectFile.Read(Bytes(file)));
    }

    /// <summary>A build before version 28 would read phrases with music between them as none: it is told the file is newer.</summary>
    [Fact]
    public void No_reader_before_version_28_may_read_the_file()
    {
        Assert.Equal((28, 28), (ProjectFile.Version, ProjectFile.MinReader));
        Assert.Equal(28, Node(ProjectFile.Write(Worked()))["minReader"]!.GetValue<int>());
    }
}