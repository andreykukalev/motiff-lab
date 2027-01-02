using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Packaged;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// What other musicians marked on a piece, kept as layers of its own (project file 29, decision record 0051, section 6): the
/// file, which version a piece is written as, and what becomes of a layer when the notes under it change.
/// </summary>
public class ReceivedMarksTests
{
    private const string Golden = "v29-received.motiff.json";

    private static readonly DateTimeOffset s_sent = new(2027, 1, 12, 9, 0, 0, TimeSpan.Zero);

    private static readonly TickSpan s_place = new(new Tick(1920), 960);

    private static Project Worked() => ProjectFile.Read(GoldenFiles.Kept("v28-worked.motiff.json"));

    private static JsonObject Node(byte[] file) => JsonNode.Parse(file)!.AsObject();

    private static byte[] Bytes(JsonNode file) => Encoding.UTF8.GetBytes(file.ToJsonString());

    /// <summary>A layer with something of each kind, on the notes <paramref name="notes"/>.</summary>
    internal static ReceivedMarks Layer(string id = "rm_1", string notes = "n_1") => new(id, "Ирина Смирнова", s_sent, notes)
    {
        Marks = Marks.Empty.WithInkAsWritten([new InkStroke("ink_1", InkTool.Pen, InkColour.Carmine, 2, new Tick(1920), 0.25, -3, [0, 0, 0.5, 4, 1, 0.5], 1)]) with
        {
            Notes = [new MarginNote("mn_1", s_place, "не спешить", s_sent)],
            Highlights = [new Highlight("hl_1", s_place, ["n_0001"], InkColour.Amber)],
            Fingering = [new Fingering("n_0001", 3)],
        },
        Phrases = OwnPhrases.Of([s_place], [], [new PhraseName(s_place.Onset, "Тема")], [], null, false),
        Categories = [.. BookmarkCategory.BuiltIn, new BookmarkCategory("c_own", "К уроку", InkColour.Forest)],
        Bookmarks = [new Bookmark("b_1", "Начало", "c_own", s_place, false, s_sent)],
        Pages = new Dictionary<string, DocumentMarks> { [PieceOriginal.DocumentId] = DocumentMarks.Empty with { Bookmarks = [new PageBookmark("pb_1", 2, "Реприза", s_sent)] } },
    };

    private static string Written(ReceivedMarks layer) => Node(ProjectFile.Write(Worked() with { Received = [layer] }))["workspace"]!["received"]![0]!.ToJsonString();

    [Fact]
    public void The_file_written_is_the_golden_and_reads_back_as_the_same_layers()
    {
        byte[] written = ProjectFile.Write(Worked() with { Received = [Layer(), new ReceivedMarks("rm_2", null, s_sent, null)] });

        GoldenFiles.AssertIs(Golden, written);
        Project read = ProjectFile.Read(written);
        Assert.False(read.IsReadOnly);
        Assert.Equal((29, 28), (Node(written)["version"]!.GetValue<int>(), Node(written)["minReader"]!.GetValue<int>()));
        Assert.Equal(["rm_1", "rm_2"], read.Received.Select(static layer => layer.Id));
        Assert.Equal(("Ирина Смирнова", s_sent, "n_1"), (read.Received[0].Signature, read.Received[0].At, read.Received[0].Notes));
        Assert.Equal((null, null), (read.Received[1].Signature, read.Received[1].Notes));
        // The musician's own marks are as they were.
        Assert.Equal(Worked().Marks, read.Marks);
        Assert.Equal(Worked().Bookmarks, read.Bookmarks);
    }

    /// <summary>A build before 1.40 goes on working at every piece that holds nothing it would lose.</summary>
    [Fact]
    public void A_piece_is_a_file_of_version_28_until_a_layer_comes_and_once_it_is_gone()
    {
        string before = GoldenFiles.Text(GoldenFiles.Kept("v28-worked.motiff.json"));

        Project with = ProjectFile.Read(ProjectFile.Write(Worked() with { Received = [Layer()] }));

        Assert.Equal(before, GoldenFiles.Text(ProjectFile.Write(Worked())));
        Assert.Equal(before, GoldenFiles.Text(ProjectFile.Write(with with { Received = [] })));
    }

    [Fact]
    public void A_layer_with_a_value_of_a_later_build_is_kept_whole_beside_the_others()
    {
        JsonObject file = Node(ProjectFile.Write(Worked() with { Received = [Layer(), Layer("rm_2")] }));
        file["workspace"]!["received"]![0]!["marks"]!["ink"]![0]!["colour"] = "silver";
        file["workspace"]!["received"]![1]!["future"] = 1;

        Project read = ProjectFile.Read(Bytes(file));

        Assert.Equal("rm_2", Assert.Single(read.Received).Id);
        Assert.Equal("received", Assert.Single(read.Unknown).List);
        Assert.True(JsonNode.DeepEquals(file, Node(ProjectFile.Write(read))), "both are written back as they came");
        Assert.Equal(29, Node(ProjectFile.Write(read with { Received = [] }))["version"]!.GetValue<int>());
    }

    /// <summary>1.40 is not the last build: what a later one adds inside a layer goes back into its file, and online, as it came.</summary>
    [Fact]
    public void A_later_builds_file_keeps_everything_a_layer_says_while_this_build_shows_it()
    {
        JsonObject file = Node(ProjectFile.Write(Worked() with { Received = [Layer()] }));
        file["version"] = 30;
        JsonNode layer = file["workspace"]!["received"]![0]!;
        foreach (JsonNode place in new[] { layer, layer["marks"]!["notes"]![0]!, layer["phrases"]!, layer["bookmarks"]!["categories"]![4]!, layer["bookmarks"]!["items"]![0]!, layer["pages"]![0]! })
        {
            place["future"] = 1;
        }

        Project read = ProjectFile.Read(Bytes(file));

        Assert.True(read.IsReadOnly);
        Assert.Equal(("Ирина Смирнова", "не спешить"), (read.Received[0].Signature, read.Received[0].Marks.Notes[0].Text));
        Assert.True(JsonNode.DeepEquals(file["workspace"]!["received"], Node(ProjectFile.Write(read))["workspace"]!["received"]));
        Assert.True(JsonNode.DeepEquals(file["workspace"]!["received"], Node(ProjectFile.Write(ProjectSync.Pulled(read, Worked())))["workspace"]!["received"]));
    }

    [Theory]
    [InlineData("""{}""")]
    [InlineData("""[1]""")]
    [InlineData("""[{"id":"rm_1","at":"2027-01-12T09:00:00Z"}]""")]
    [InlineData("""[LAYER,LAYER]""")]
    public void Layers_that_are_no_layers_are_damage(string received)
    {
        JsonObject file = Node(ProjectFile.Write(Worked()));
        file["workspace"]!["received"] = JsonNode.Parse(received.Replace("LAYER", Written(Layer()), StringComparison.Ordinal));

        Assert.Throws<ProjectFileException>(() => ProjectFile.Read(Bytes(file)));
    }

    [Fact]
    public void A_layer_taken_away_on_one_iPad_and_one_added_on_the_other_both_hold_after_the_merge()
    {
        Project @base = ProjectMergeTests.Piece() with { Received = [Layer()] };
        Project here = @base with { Received = [] };
        Project online = @base with { Received = [Layer(), Layer("rm_2")] };

        SyncResolution resolved = ProjectSync.Resolve(here, s_sent.AddMinutes(1), online, s_sent, ProjectMergeTests.CopyTitle, "p_copy", null, @base);

        Assert.True(resolved.Merged);
        Assert.Empty(resolved.Conflicts);
        Assert.Equal("rm_2", Assert.Single(resolved.Kept.Received).Id);
    }

    [Fact]
    public void A_copy_of_the_piece_with_a_layer_the_other_lacks_is_not_joined_away()
    {
        Project piece = ProjectMergeTests.Piece();

        Assert.False(SamePiece.AddsNothingTo(piece with { Received = [Layer()] }, piece));
        Assert.True(SamePiece.AddsNothingTo(piece, piece with { Received = [Layer()] }));
    }

    [Fact]
    public void A_page_put_into_the_notes_moves_the_layer_on_them_and_leaves_one_on_other_notes()
    {
        Project read = ProjectFile.Read(Encoding.UTF8.GetBytes(PageInsertTests.Read(3, PageInsertTests.Page("C"), PageInsertTests.Page("E"))));
        var second = new TickSpan(new Tick(2 * 1920), 1920);
        ReceivedMarks Layered(string notes) => new("rm_" + notes, null, s_sent, notes)
        {
            Marks = Marks.Empty.AddNote(new MarginNote("mn_1", second, "тише", s_sent)),
            Phrases = OwnPhrases.Of([second], [], [], [], null, false),
            Bookmarks = [new Bookmark("b_1", "Реприза", BookmarkCategory.PractiseId, second, false, s_sent)],
        };

        Project inserted = ScanPageInsert.Into(read with { Received = [Layered(read.NotesId), Layered("n_9")] }, 2, Encoding.UTF8.GetBytes(PageInsertTests.Page("G")), null, 3).Project!;

        static TickSpan[] Places(ReceivedMarks layer) => [layer.Marks.Notes[0].Span, layer.Phrases.Spans[0], layer.Bookmarks[0].Span];
        var moved = new TickSpan(new Tick(4 * 1920), 1920);
        Assert.Equal([moved, moved, moved], Places(inserted.Received[0]));
        Assert.Equal([second, second, second], Places(inserted.Received[1]));
    }

    [Fact]
    public void Deleting_the_notes_under_a_layer_leaves_only_its_marks_on_the_pages()
    {
        Project sources = ProjectFile.Read(GoldenFiles.Kept("v28-sources.motiff.json"));
        ReceivedMarks none = new("rm_2", null, s_sent, "n_1") { Marks = Layer().Marks };

        Project left = (sources with { Received = [Layer(), none, Layer("rm_3", sources.NotesId)] }).DeleteNotes("n_1");

        Assert.Equal(["rm_1", "rm_3"], left.Received.Select(static layer => layer.Id));
        Assert.Equal((null, true, 0), (left.Received[0].Notes, left.Received[0].Marks.IsEmpty, left.Received[0].Bookmarks.Count));
        Assert.Equal("Реприза", left.Received[0].Pages[PieceOriginal.DocumentId].Bookmarks[0].Name);
        Assert.Equal(Layer().Marks, left.Received[1].Marks);
    }

    [Fact]
    public void What_one_musician_sent_is_not_sent_on_to_another()
    {
        Project project = Worked() with { Received = [Layer()] };

        Assert.Empty(SharedPiece.Of(project, new HashSet<string>(), marks: true, s_sent).Received);
    }
}