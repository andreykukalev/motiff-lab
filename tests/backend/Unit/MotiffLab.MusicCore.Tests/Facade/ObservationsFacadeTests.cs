using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Facade;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>The musician's own observations through the facade, on piece 0 (docs/observations-file.md).</summary>
public class ObservationsFacadeTests
{
    private readonly MusicCoreFacade _facade = new();

    /// <summary>The answer of a call on piece 0; with <paramref name="error"/>, the error it must answer.</summary>
    private JsonNode Call(string name, JsonObject request, string? error = null)
    {
        JsonNode answer = JsonNode.Parse(_facade.Call(0, name, request.ToJsonString()))!;
        Assert.Equal(error, answer["error"]?.GetValue<string>());
        return answer;
    }

    private static string File(JsonNode answer) => answer["file"]!.GetValue<string>();

    private static List<string> Texts(JsonNode answer) => [.. answer["observations"]!.AsArray().Select(static observation => observation!["text"]!.GetValue<string>())];

    [Fact]
    public void No_file_is_no_observations_and_every_edit_answers_the_file_to_keep()
    {
        JsonNode none = Call("observations", []);
        Assert.Empty(Texts(none));

        JsonNode first = Call("observations.add", new() { ["text"] = "Бас стоит", ["now"] = "2026-12-19T10:00:00Z" });
        Assert.Equal("obs_0001", first["id"]!.GetValue<string>());
        JsonNode second = Call("observations.add", new() { ["file"] = File(first), ["text"] = "Мелодия качается", ["now"] = "2026-12-22T10:00:00Z" });
        JsonNode edited = Call("observations.edit", new() { ["file"] = File(second), ["id"] = "obs_0001", ["text"] = "Бас держит", ["now"] = "2026-12-23T10:00:00Z" });

        Assert.Equal(["Мелодия качается", "Бас держит"], Texts(Call("observations", new() { ["file"] = File(edited) })));
        Assert.StartsWith("2026-12-19T10:00:00", edited["observations"]![1]!["createdAt"]!.GetValue<string>(), StringComparison.Ordinal);
        Assert.StartsWith("2026-12-23T10:00:00", edited["observations"]![1]!["updatedAt"]!.GetValue<string>(), StringComparison.Ordinal);
        Assert.False(edited["readOnly"]!.GetValue<bool>());
    }

    /// <summary>«Вернуть»: the observation deleted comes back with its time and what a later build kept in it.</summary>
    [Fact]
    public void A_deleted_observation_is_answered_whole_and_put_back()
    {
        string file = File(Call("observations.add", new() { ["text"] = "Бас стоит", ["now"] = "2026-12-19T10:00:00Z" }))
            .Replace("\"id\": \"obs_0001\",", "\"id\": \"obs_0001\", \"place\": {\"piece\": \"p_a\"},", StringComparison.Ordinal);

        JsonNode deleted = Call("observations.delete", new() { ["file"] = file, ["id"] = "obs_0001" });
        JsonNode back = Call("observations.restore", new() { ["file"] = File(deleted), ["observation"] = deleted["removed"]!.DeepClone() });

        Assert.Empty(Texts(deleted));
        Assert.Equal(File(Call("observations", new() { ["file"] = file })), File(back));
        Assert.Contains("p_a", File(back), StringComparison.Ordinal);
    }

    [Fact]
    public void One_not_there_no_words_a_damaged_file_and_a_later_builds_file_are_refused()
    {
        string file = File(Call("observations.add", new() { ["text"] = "Бас стоит" }));
        string newer = file.Replace("\"version\": 1", "\"version\": 2", StringComparison.Ordinal);

        Call("observations.delete", new() { ["file"] = file, ["id"] = "obs_9" }, "notFound");
        Call("observations.edit", new() { ["file"] = file, ["id"] = "obs_0001", ["text"] = " " }, "badRequest");
        Call("observations.add", new() { ["text"] = "\n" }, "badRequest");
        Call("observations.restore", new() { ["file"] = file }, "badRequest");
        Call("observations.restore", new() { ["file"] = file, ["observation"] = new JsonObject { ["id"] = "obs_2" } }, "badRequest");
        Call("observations", new() { ["file"] = "{}" }, "badRequest");
        Assert.True(Call("observations", new() { ["file"] = newer })["readOnly"]!.GetValue<bool>());
        Call("observations.add", new() { ["file"] = newer, ["text"] = "Бас" }, "readOnly");
    }
}