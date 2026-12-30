using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Drafts;

using static MotiffLab.MusicCore.Tests.Projects.Drafts.DraftFixtures;
using static MotiffLab.MusicCore.Tests.Projects.Drafts.GuitarDraftTests;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The guitar draft in the project file (version 21; decision record 0038, section 8; docs/project-file.md, "Drafts"):
/// its "guitar" and its «другая струна» steps written and read back the same, a value this build does not know keeping
/// the whole draft unknown, and «другая струна» outside a guitar draft damage.
/// </summary>
public class GuitarDraftFormatTests
{
    private const string Golden = "v28-guitar.motiff.json";

    /// <summary>
    /// The drafts' two bars as a guitar draft «Мелодия и бас», capo 2 asked for, with two «другая струна»: the player's, and
    /// one in a group the assistant proposed.
    /// </summary>
    private static Draft Worked()
    {
        Draft draft = Drafts.GuitarDraftTests.Guitar();
        (FrettedNote one, FretPosition oneTo) = Movable(draft);
        Draft moved = GuitarDraft.Moved(draft, one.Note.Id, oneTo, At.AddMinutes(1));
        (FrettedNote two, FretPosition twoTo) = Movable(moved, besides: one.Note.Id);
        moved = GuitarDraft.Moved(moved, two.Note.Id, twoTo, At.AddMinutes(2));
        DraftStep[] steps = [moved.Steps[0], moved.Steps[1] with { Group = "g_1", Origin = "assistant" }];
        return new Draft(moved.Id, moved.Name, moved.CreatedAt, moved.Places, moved.Shelf, steps, moved.Next) { Guitar = moved.Guitar };
    }

    private static JsonObject Node(byte[] bytes) => JsonNode.Parse(bytes)!.AsObject();

    private static byte[] Bytes(JsonNode node) => Encoding.UTF8.GetBytes(node.ToJsonString());

    [Fact]
    public void The_file_written_is_the_golden_of_version_21_and_reads_back_as_the_same_guitar_draft()
    {
        Draft worked = Worked();
        GoldenFiles.AssertIs(Golden, ProjectFile.Write(Piece(worked)), ["v21-guitar.motiff.json", "v22-guitar.motiff.json", "v23-guitar.motiff.json", "v24-guitar.motiff.json", "v25-guitar.motiff.json", "v26-guitar.motiff.json", "v27-guitar.motiff.json"]);

        Draft read = Assert.Single(ProjectFile.Read(GoldenFiles.Kept(Golden)).Drafts);
        DraftGuitar guitar = read.Guitar!;
        Assert.Equal(GuitarInstrument.Standard.Strings, guitar.Instrument.Strings);
        Assert.Equal((GuitarInstrument.Standard.Frets, 2, false), (guitar.Instrument.Frets, guitar.Capo, guitar.CapoChosen));
        Assert.Equal(worked.Guitar!.Positions, guitar.Positions);
        Assert.Equal(["player", "assistant"], read.Steps.Select(step => step.Origin ?? "player"));
        Assert.Equal(worked.Steps.Cast<DraftString>().Select(step => (step.Note, step.Position)), read.Steps.Cast<DraftString>().Select(step => (step.Note, step.Position)));
        GuitarVersion version = GuitarDraft.Of(read).Version;
        Assert.Equal(GuitarDraft.Of(worked).Version.Notes.Select(note => (note.Note.Id, note.Position)), version.Notes.Select(note => (note.Note.Id, note.Position)));
        Assert.Equal(2, version.Chosen!.Count);
    }

    [Fact]
    public void A_draft_of_version_20_reads_as_before_with_no_guitar()
    {
        Project read = ProjectFile.Read(GoldenFiles.Kept("v20-drafts.motiff.json"));

        Assert.All(read.Drafts, draft => Assert.Null(draft.Guitar));
        Assert.DoesNotContain("\"guitar\"", GoldenFiles.Text(ProjectFile.Write(read)), StringComparison.Ordinal);
    }

    [Theory]
    [InlineData("guitar/level")]
    [InlineData("guitar/strategy")]
    [InlineData("steps/0/kind")]
    public void A_value_this_build_does_not_know_keeps_the_whole_guitar_draft_unknown_and_written_back(string path)
    {
        JsonObject file = Node(GoldenFiles.Kept(Golden));
        Set(Written(file), path.Split('/'), "FutureValue");

        Project project = ProjectFile.Read(Bytes(file));

        Assert.Empty(project.Drafts);
        Assert.Equal((Project.DraftsList, "d_1"), (Assert.Single(project.Unknown).List, project.Unknown[0].Id));
        Assert.True(JsonNode.DeepEquals(file, Node(ProjectFile.Write(project))), "the file is written back whole");
    }

    [Fact]
    public void Another_string_in_a_draft_that_is_not_a_guitar_draft_is_damage()
    {
        JsonObject file = Node(GoldenFiles.Kept(Golden));
        Written(file).Remove("guitar");

        ProjectFileException refused = Assert.Throws<ProjectFileException>(() => ProjectFile.Read(Bytes(file)));

        Assert.StartsWith("This project file is damaged", refused.Message);
    }

    [Fact]
    public void A_guitar_draft_with_no_steps_reads_with_no_place_chosen()
    {
        JsonObject file = Node(GoldenFiles.Kept(Golden));
        Written(file)["steps"] = new JsonArray();

        Draft read = Assert.Single(ProjectFile.Read(Bytes(file)).Drafts);

        Assert.Empty(GuitarDraft.Of(read).Version.Chosen!);
        Assert.Equal(GuitarDraft.Of(Drafts.GuitarDraftTests.Guitar()).Version.Notes.Select(note => note.Position), GuitarDraft.Of(read).Version.Notes.Select(note => note.Position));
    }

    /// <summary>The guitar draft as the file has it.</summary>
    private static JsonObject Written(JsonObject file) => file["workspace"]!["drafts"]![0]!.AsObject();

    private static void Set(JsonNode node, string[] path, string value)
    {
        foreach (string part in path[..^1])
        {
            node = int.TryParse(part, out int index) ? node[index]! : node[part]!;
        }

        node[path[^1]] = value;
    }
}