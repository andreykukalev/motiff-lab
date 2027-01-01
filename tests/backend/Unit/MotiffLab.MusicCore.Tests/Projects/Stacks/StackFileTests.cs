using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Stacks;

namespace MotiffLab.MusicCore.Tests.Projects.Stacks;

/// <summary>The stack file (docs/stack-file.md) and the facade's stack.resolve, which the iPad sends its own stack to.</summary>
public class StackFileTests
{
    private const string Written = """
        {"format":"motiff-lab-stack","version":1,"minReader":1,
         "pieces":[{"id":"p_a","at":1000},{"id":"p_b","at":2000}],
         "removed":[{"id":"p_c","at":3000}],
         "arranged":4000,"playlist":"list_1","linked":5000}
        """;

    private static JsonObject Json(string text) => JsonNode.Parse(text)!.AsObject();

    private static SharedStack Read(JsonObject file) => StackFile.Read(Encoding.UTF8.GetBytes(file.ToJsonString()));

    private static string Saved(SharedStack stack) => JsonNode.Parse(StackFile.Write(stack))!.ToJsonString();

    [Fact]
    public void A_file_reads_back_the_same_with_the_fields_a_later_build_added()
    {
        JsonObject file = Json(Written);
        file["pieces"]![1]!["future"] = true;
        file["future"] = "later";

        SharedStack read = Read(file);

        Assert.Equal(["p_a", "p_b"], read.Pieces.Select(static piece => piece.Id));
        Assert.Equal(file.ToJsonString(), Saved(read));
    }

    [Fact]
    public void A_piece_both_on_the_stack_and_taken_off_goes_by_the_later_of_the_two()
    {
        JsonObject file = Json(Written);
        file["removed"] = JsonNode.Parse("""[{"id":"p_a","at":1000},{"id":"p_b","at":2001}]""");

        SharedStack read = Read(file);

        Assert.Equal("p_a", Assert.Single(read.Pieces).Id);
        Assert.Equal("p_b", Assert.Single(read.Removed).Id);
    }

    [Fact]
    public void A_later_version_reads_read_only_or_is_refused_by_its_oldest_reader()
    {
        JsonObject file = Json(Written);
        file["version"] = 2;
        Assert.True(Read(file).IsReadOnly);

        file["minReader"] = 2;
        Assert.Contains("stack", Assert.Throws<ProjectFileException>(() => Read(file)).Message, StringComparison.Ordinal);
        Assert.Equal(new StackEnvelope(2, 2), StackEnvelope.Read(Encoding.UTF8.GetBytes(file.ToJsonString())));
    }

    [Theory]
    [InlineData("format", "\"motiff-lab-playlists\"")]
    [InlineData("pieces", "null")]
    [InlineData("pieces", """[{"id":"p_a"}]""")]
    [InlineData("pieces", """[{"id":"p_a","at":"2027-01-02T10:00:00Z"}]""")]
    [InlineData("removed", """[{"id":"","at":1000}]""")]
    [InlineData("linked", "-5")]
    [InlineData("playlist", "5")]
    public void A_damaged_file_is_refused(string field, string value)
    {
        JsonObject file = Json(Written);
        file[field] = JsonNode.Parse(value);

        Assert.Throws<ProjectFileException>(() => Read(file));
    }

    [Fact]
    public void Resolve_answers_the_stack_to_keep_and_the_file_to_send_only_when_the_online_copy_differs()
    {
        var facade = new MusicCoreFacade();
        JsonObject here = Json("""{"pieces":[{"id":"p_a","at":1000}],"removed":[{"id":"p_b","at":2500}],"arranged":0,"playlist":null,"linked":0}""");
        JsonNode Resolve(string online) => JsonNode.Parse(facade.Call(0, "stack.resolve", new JsonObject
        {
            ["here"] = here.DeepClone(),
            ["online"] = online,
            ["known"] = true,
            ["now"] = 6000,
        }.ToJsonString()))!;

        JsonNode merged = Resolve(Written);
        string file = merged["file"]!.GetValue<string>();
        Assert.Equal("p_a", Assert.Single(merged["stack"]!["pieces"]!.AsArray())!["id"]!.GetValue<string>());
        Assert.Equal("list_1", merged["stack"]!["playlist"]!.GetValue<string>());

        here = merged["stack"]!.DeepClone().AsObject();
        JsonNode again = Resolve(file);
        Assert.Null(again["file"]);
        Assert.Equal(merged["stack"]!.ToJsonString(), again["stack"]!.ToJsonString());
        Assert.False(again["readOnly"]!.GetValue<bool>());
    }

    /// <summary>The first save, and the one after everything online was erased.</summary>
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void A_stack_sent_where_there_is_none_keeps_the_fields_a_later_build_added(bool known)
    {
        JsonObject file = Json(Written);
        file["future"] = "later";

        StackResolution resolved = StackMerge.Resolve(Read(file), online: null, known, now: 6000, new Dictionary<string, string>());

        Assert.Equal("later", JsonNode.Parse(Saved(resolved.Kept))!["future"]!.GetValue<string>());
    }

    [Theory]
    [InlineData("here")]
    [InlineData("known")]
    [InlineData("now")]
    public void Resolve_refuses_a_request_without_a_field_it_needs(string missing)
    {
        JsonObject request = Json("""{"here":{"pieces":[],"removed":[],"arranged":0,"playlist":null,"linked":0},"known":true,"now":6000}""");
        Assert.DoesNotContain("badRequest", new MusicCoreFacade().Call(0, "stack.resolve", request.ToJsonString()), StringComparison.Ordinal);

        request.Remove(missing);

        Assert.Contains("\"badRequest\"", new MusicCoreFacade().Call(0, "stack.resolve", request.ToJsonString()), StringComparison.Ordinal);
    }
}