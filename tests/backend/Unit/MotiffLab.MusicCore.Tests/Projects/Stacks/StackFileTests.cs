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
         "pieces":[{"id":"p_a","at":"2027-01-02T10:00:00.123Z"},{"id":"p_b","at":"2027-01-02T10:01:00.000Z"}],
         "removed":[{"id":"p_c","at":"2027-01-02T10:02:00.000Z"}],
         "arranged":"2027-01-02T10:03:00.000Z","playlist":"list_1","linked":"2027-01-02T10:04:00.000Z"}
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
        file["removed"] = JsonNode.Parse("""[{"id":"p_a","at":"2027-01-02T10:00:00.123Z"},{"id":"p_b","at":"2027-01-02T10:05:00Z"}]""");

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
        Assert.Throws<ProjectFileException>(() => Read(file));
        Assert.Equal(new StackEnvelope(2, 2), StackEnvelope.Read(Encoding.UTF8.GetBytes(file.ToJsonString())));
    }

    [Theory]
    [InlineData("format", "\"motiff-lab-playlists\"")]
    [InlineData("pieces", "null")]
    [InlineData("pieces", """[{"id":"p_a"}]""")]
    [InlineData("pieces", """[{"id":"p_a","at":"yesterday"}]""")]
    [InlineData("removed", """[{"id":"","at":"2027-01-02T10:00:00Z"}]""")]
    [InlineData("linked", "5")]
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
        JsonObject here = Json("""{"pieces":[{"id":"p_a","at":"2027-01-02T10:00:00.123Z"}],"removed":[{"id":"p_b","at":"2027-01-02T11:00:00Z"}]}""");
        JsonNode Resolve(string online) => JsonNode.Parse(facade.Call(0, "stack.resolve", new JsonObject
        {
            ["here"] = here.DeepClone(),
            ["online"] = online,
            ["known"] = true,
            ["now"] = "2027-01-02T12:00:00Z",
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

    [Fact]
    public void Resolve_refuses_a_request_without_the_stack_or_the_time()
    {
        var facade = new MusicCoreFacade();
        Assert.Contains("\"badRequest\"", facade.Call(0, "stack.resolve", """{"now":"2027-01-02T12:00:00Z"}"""), StringComparison.Ordinal);
        Assert.Contains("\"badRequest\"", facade.Call(0, "stack.resolve", """{"here":{"pieces":[],"removed":[]}}"""), StringComparison.Ordinal);
    }
}