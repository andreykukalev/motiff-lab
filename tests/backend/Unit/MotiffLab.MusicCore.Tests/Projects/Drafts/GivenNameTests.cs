using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Drafts;

namespace MotiffLab.MusicCore.Tests.Projects.Drafts;

/// <summary>What the app named a draft by, kept beside its name (project file 29).</summary>
public class GivenNameTests
{
    private static Project Drafted() => ProjectFile.Read(GoldenFiles.Kept("v28-drafts.motiff.json"));

    private static JsonObject Node(byte[] file) => JsonNode.Parse(file)!.AsObject();

    private static Project With(GivenName? given)
    {
        Project project = Drafted();
        return project with { Drafts = [project.Drafts[0] with { Given = given }, .. project.Drafts.Skip(1)] };
    }

    private static Project Given(string json)
    {
        JsonObject file = Node(ProjectFile.Write(Drafted()));
        file["workspace"]!["drafts"]![0]!["given"] = JsonNode.Parse(json);
        return ProjectFile.Read(Encoding.UTF8.GetBytes(file.ToJsonString()));
    }

    private static readonly MusicalKey s_cMinor = new(-3, KeyMode.Minor);

    private static readonly (GivenName Given, string Json)[] s_kinds =
    [
        (new NumberedName(2), """{"kind":"numbered","number":2}"""),
        (new MovedName(3, s_cMinor), """{"kind":"moved","semitones":3,"key":{"fifths":-3,"mode":"minor"}}"""),
        (new MovedName(-2, null), """{"kind":"moved","semitones":-2}"""),
        (new GuitarName(GuitarLevel.MelodyAndBass, 3, s_cMinor), """{"kind":"guitar","level":"melodyAndBass","semitones":3,"key":{"fifths":-3,"mode":"minor"}}"""),
        (new GuitarName(GuitarLevel.Melody, null, null), """{"kind":"guitar","level":"melody"}"""),
    ];

    [Fact]
    public void Each_kind_is_written_beside_the_name_and_read_back()
    {
        foreach ((GivenName given, string json) in s_kinds)
        {
            byte[] written = ProjectFile.Write(With(given));

            JsonNode draft = Node(written)["workspace"]!["drafts"]![0]!;
            Assert.Equal(json, draft["given"]!.ToJsonString());
            Assert.Equal(Drafted().Drafts[0].Name, draft["name"]!.GetValue<string>());
            Assert.Equal(29, Node(written)["version"]!.GetValue<int>());
            Assert.Equal(given, ProjectFile.Read(written).Drafts[0].Given);
            Assert.Equal(written, ProjectFile.Write(ProjectFile.Read(written)));
        }
    }

    [Fact]
    public void A_draft_of_an_earlier_file_says_nothing_and_its_file_stays_as_it_was()
    {
        Assert.All(Drafted().Drafts, static draft => Assert.Null(draft.Given));
        Assert.Equal(GoldenFiles.Text(GoldenFiles.Kept("v28-drafts.motiff.json")), GoldenFiles.Text(ProjectFile.Write(Drafted())));
    }

    [Theory]
    [InlineData("""{"kind":"moved","semitones":"три"}""")]
    [InlineData("""{"kind":"moved","semitones":0}""")]
    [InlineData("""{"kind":"moved","semitones":13}""")]
    [InlineData("""{"kind":"guitar","level":"melody","semitones":-2147483648}""")]
    [InlineData("""{"kind":"numbered","number":0}""")]
    [InlineData("""{"kind":"moved","semitones":1,"key":{"fifths":99,"mode":"minor"}}""")]
    [InlineData("""{"kind":"guitar","level":"harmonics"}""")]
    [InlineData("""{"kind":"later","of":[1,2]}""")]
    [InlineData("\"черновик\"")]
    [InlineData("""{"kind":"numbered","number":2,"of":5}""")]
    [InlineData("""{"kind":"moved","semitones":1,"key":{"fifths":0,"mode":"major","from":1}}""")]
    public void One_this_build_cannot_read_leaves_the_name_as_written_and_is_written_back(string json)
    {
        Project read = Given(json);

        Assert.Equal(Drafted().Drafts[0].Name, read.Drafts[0].Name);
        Assert.IsType<UnreadName>(read.Drafts[0].Given);
        Assert.Equal(read.Drafts[0].Name, read.Drafts[0].NameIn(Words.For("en")));
        Assert.True(JsonNode.DeepEquals(JsonNode.Parse(json), Node(ProjectFile.Write(read))["workspace"]!["drafts"]![0]!["given"]));
    }

    [Theory]
    [InlineData(0, "Черновик 2", "Draft 2")]
    [InlineData(1, "В до миноре", "In C minor")]
    [InlineData(2, "−2 полутона", "−2 semitones")]
    [InlineData(3, "Гитара · мелодия и бас · в до миноре", "Guitar · melody and bass · in C minor")]
    [InlineData(4, "Гитара · мелодия", "Guitar · melody")]
    public void Each_kind_is_said_in_the_language_asked(int kind, string russian, string english)
    {
        Draft draft = With(s_kinds[kind].Given).Drafts[0];

        Assert.Equal((russian, english), (draft.NameIn(Words.For("ru")), draft.NameIn(Words.For("en"))));
    }

    [Fact]
    public void The_musicians_own_name_stays_in_every_language()
    {
        Draft draft = With(new NumberedName(2)).Drafts[0].Renamed("К концерту");

        Assert.Equal("К концерту", draft.NameIn(Words.For("en")));
    }

    [Fact]
    public void The_next_number_names_no_draft_in_any_language()
    {
        Project project = Drafted();
        int next = project.Drafts.Count + 1;
        Project With(Draft first) => project with { Drafts = [first, .. project.Drafts.Skip(1)] };

        Assert.Equal(new NumberedName(next), NumberedName.Next(project));
        Assert.Equal(new NumberedName(next + 1), NumberedName.Next(With(project.Drafts[0] with { Given = new NumberedName(next) })));
        Assert.Equal(new NumberedName(next + 1), NumberedName.Next(With(project.Drafts[0].Renamed($"Черновик {next}"))));
        Assert.Equal(new NumberedName(next + 1), NumberedName.Next(With(project.Drafts[0].Renamed($"Draft {next}"))));
    }

    [Fact]
    public void A_change_of_the_draft_keeps_it_and_the_musicians_own_name_takes_its_place()
    {
        Draft draft = With(new NumberedName(2)).Drafts[0];

        Assert.Equal(new NumberedName(2), draft.WithoutPlace(draft.Places[^1].Id).Given);
        Assert.Equal(new NumberedName(2), draft.With(number => new DraftTempo(number, draft.CreatedAt, draft.Places[0].Id, 90)).Given);
        Assert.Null(draft.Renamed("К концерту").Given);
    }
}