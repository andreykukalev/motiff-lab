using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Answers;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>A question's context in the assistant's tests: one made of facts alone, and the parts of one music-core wrote.</summary>
internal static class Contexts
{
    /// <summary>A context whose app layer holds these facts (JSON objects), and nothing else but <paramref name="more"/> fields.</summary>
    public static JsonElement ContextOf(string facts, string more = "") => AssistantScores.Json($$"""
        {"version": 3, "question": {"about": "piece"}, "title": null, "composer": null,
         "layers": {"notes": [], "app": [{"part": "piece.facts", "about": "", "state": "given", "items": [{{facts}}] }], "musician": [] }{{more}} }
        """);

    /// <summary>The items of a context's part.</summary>
    public static JsonElement[] Part(JsonElement context, string name) => [.. PartOf(context, name).GetProperty("items").EnumerateArray()];

    /// <summary>A context's part as it is written.</summary>
    public static JsonElement PartOf(JsonElement context, string name) =>
        context.GetProperty("layers").EnumerateObject().SelectMany(static layer => layer.Value.EnumerateArray()).Single(part => part.GetProperty("part").GetString() == name);

    /// <summary>The words of a line, each link as [words → what it links].</summary>
    public static string Line(IEnumerable<AnswerInline> inlines) => string.Concat(inlines.Select(static inline =>
        inline.IsPlain ? inline.Text : $"[{inline.Text} → {inline.Fact ?? inline.Term ?? $"{inline.Bars!.From}-{inline.Bars.To}"}]"));
}