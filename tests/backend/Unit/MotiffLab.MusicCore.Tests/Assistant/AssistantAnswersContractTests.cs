using System.Runtime.CompilerServices;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>
/// The assistant's answers as data (docs/assistant-answer.md): tests/contracts/assistant-answers.json holds one example for
/// each board of the answer, and the reply music-core makes of what the model wrote there. The iPad's
/// AssistantAnswerTests.swift reads the same replies. Run the tests with MOTIFF_UPDATE_SNAPSHOTS=1 to write the replies
/// again after a deliberate change.
/// </summary>
public class AssistantAnswersContractTests
{
    private static readonly JsonSerializerOptions s_written = new()
    {
        WriteIndented = true,
        IndentSize = 1,
        NewLine = "\n",
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
    };

    [Fact]
    public void Each_example_is_the_reply_to_what_the_model_wrote()
    {
        string kept = File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Contracts", "assistant-answers.json"));
        JsonNode file = JsonNode.Parse(kept)!;
        foreach (JsonObject example in file["cases"]!.AsArray().OfType<JsonObject>())
        {
            example["reply"] = Reply(example, Words.For(file["language"]!.GetValue<string>()));
        }

        string written = file.ToJsonString(s_written) + "\n";
        if (Environment.GetEnvironmentVariable("MOTIFF_UPDATE_SNAPSHOTS") == "1")
        {
            File.WriteAllText(SourcePath(), written);
            return;
        }

        Assert.True(written == kept, "tests/contracts/assistant-answers.json differs from music-core's replies (MOTIFF_UPDATE_SNAPSHOTS=1 writes it again)");
    }

    [Fact]
    public void A_checked_answer_read_again_from_its_markup_is_the_same()
    {
        JsonNode file = JsonNode.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Contracts", "assistant-answers.json")))!;
        foreach (JsonObject example in file["cases"]!.AsArray().OfType<JsonObject>())
        {
            var again = (JsonObject)example.DeepClone();
            again["model"] = example["reply"]!["text"]!.GetValue<string>();
            Assert.Equal(example["reply"]!.ToJsonString(s_written), Reply(again, Words.Russian).ToJsonString(s_written));
        }
    }

    private static JsonNode Reply(JsonObject example, Words words)
    {
        ToolOutcome[] results = [.. example["results"]!.AsArray().Select(static result => new ToolOutcome(result!["id"]!.GetValue<string>(), result["name"]!.GetValue<string>(), Element(result["content"]!)))];
        CheckedAnswer answer = AnswerCheck.Check(example["model"]!.GetValue<string>(), Element(example["context"]!), results, words)!;
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer))
        {
            TurnReply.Answered(answer).Write(json);
        }

        return JsonNode.Parse(buffer.ToArray())!;
    }

    private static JsonElement Element(JsonNode node) => JsonSerializer.SerializeToElement(node);

    private static string SourcePath([CallerFilePath] string here = "") =>
        Path.GetFullPath(Path.Combine(Path.GetDirectoryName(here)!, "..", "..", "..", "..", "contracts", "assistant-answers.json"));
}