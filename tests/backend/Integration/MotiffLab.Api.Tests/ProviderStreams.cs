using System.Text;
using System.Text.Json.Nodes;

namespace MotiffLab.Api.Tests;

/// <summary>
/// The providers' event streams for a whole reply, event by event as their documentation gives them: Claude's Messages
/// (platform.claude.com, "Streaming messages") and the Responses API's (developers.openai.com, "Streaming events"). Every
/// text comes in pieces of a few characters, so a mark or a link is cut between two.
/// </summary>
internal static class ProviderStreams
{
    private const int Piece = 5;

    /// <summary>The stream of a Claude <paramref name="message"/>.</summary>
    public static string Claude(string message)
    {
        JsonNode whole = JsonNode.Parse(message)!;
        JsonNode start = whole.DeepClone();
        start["content"] = new JsonArray();
        start["stop_reason"] = null;
        start["usage"]!["output_tokens"] = 1;
        var events = new List<JsonObject> { new() { ["type"] = "message_start", ["message"] = start }, new() { ["type"] = "ping" } };
        foreach ((JsonNode? block, int index) in whole["content"]!.AsArray().Select(static (block, index) => (block, index)))
        {
            events.AddRange(Block(block!, index));
        }

        events.Add(new JsonObject
        {
            ["type"] = "message_delta",
            ["delta"] = new JsonObject { ["stop_reason"] = whole["stop_reason"]!.DeepClone(), ["stop_sequence"] = null },
            ["usage"] = new JsonObject { ["output_tokens"] = whole["usage"]!["output_tokens"]!.DeepClone() },
        });
        events.Add(new JsonObject { ["type"] = "message_stop" });
        return Written(events);
    }

    /// <summary>The stream of a Responses <paramref name="response"/>.</summary>
    public static string Responses(string response)
    {
        JsonNode whole = JsonNode.Parse(response)!;
        JsonNode created = whole.DeepClone();
        created["status"] = "in_progress";
        created["output"] = new JsonArray();
        created["usage"] = null;
        var events = new List<JsonObject> { new() { ["type"] = "response.created", ["response"] = created } };
        foreach ((JsonNode? item, int index) in whole["output"]!.AsArray().Select(static (item, index) => (item, index)))
        {
            events.Add(new JsonObject { ["type"] = "response.output_item.added", ["output_index"] = index, ["item"] = item!.DeepClone() });
            foreach ((JsonNode? part, int content) in (item["content"] as JsonArray ?? []).Select(static (part, content) => (part, content)))
            {
                events.AddRange(Pieces(part!["text"]?.GetValue<string>() ?? "").Select(piece => new JsonObject
                {
                    ["type"] = "response.output_text.delta",
                    ["item_id"] = item["id"]!.DeepClone(),
                    ["output_index"] = index,
                    ["content_index"] = content,
                    ["delta"] = piece,
                    ["logprobs"] = new JsonArray(),
                }));
            }

            events.Add(new JsonObject { ["type"] = "response.output_item.done", ["output_index"] = index, ["item"] = item.DeepClone() });
        }

        events.Add(new JsonObject { ["type"] = $"response.{whole["status"]!.GetValue<string>()}", ["response"] = whole.DeepClone() });
        for (int number = 0; number < events.Count; number++)
        {
            events[number]["sequence_number"] = number;
        }

        return Written(events);
    }

    /// <summary>The stream up to the event after the first whose data holds <paramref name="text"/>: a connection that was lost there.</summary>
    public static string LostAfter(string stream, string text) => stream[..(stream.IndexOf("\n\n", stream.IndexOf(text, StringComparison.Ordinal), StringComparison.Ordinal) + 2)];

    private static IEnumerable<JsonObject> Block(JsonNode block, int index)
    {
        string type = block["type"]!.GetValue<string>();
        JsonNode begun = block.DeepClone();
        (string Delta, string Field, string Whole)? grows = null;
        if (type == "text")
        {
            begun["text"] = "";
            grows = ("text_delta", "text", block["text"]!.GetValue<string>());
        }
        else if (type == "tool_use")
        {
            begun["input"] = new JsonObject();
            grows = ("input_json_delta", "partial_json", block["input"]!.ToJsonString());
        }

        yield return new JsonObject { ["type"] = "content_block_start", ["index"] = index, ["content_block"] = begun };
        foreach (string piece in Pieces(grows?.Whole ?? ""))
        {
            yield return new JsonObject { ["type"] = "content_block_delta", ["index"] = index, ["delta"] = new JsonObject { ["type"] = grows!.Value.Delta, [grows.Value.Field] = piece } };
        }

        yield return new JsonObject { ["type"] = "content_block_stop", ["index"] = index };
    }

    private static IEnumerable<string> Pieces(string text) => text.Chunk(Piece).Select(static piece => new string(piece));

    private static string Written(IEnumerable<JsonObject> events)
    {
        var stream = new StringBuilder();
        foreach (JsonObject one in events)
        {
            stream.Append("event: ").Append(one["type"]!.GetValue<string>()).Append('\n').Append("data: ").Append(one.ToJsonString()).Append("\n\n");
        }

        return stream.ToString();
    }
}
