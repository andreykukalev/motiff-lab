using System.Text.Json;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>The facts an answer may link, read from a question's context: the items of its app layer, the only ones with an id.</summary>
internal static class ContextFacts
{
    /// <summary>Every fact of the context, the place's before the piece's.</summary>
    public static IEnumerable<JsonElement> Of(JsonElement context) =>
        context.ValueKind == JsonValueKind.Object && context.TryGetProperty("layers", out JsonElement layers) && layers.ValueKind == JsonValueKind.Object
        && layers.TryGetProperty(ContextParts.Id(ContextLayer.App), out JsonElement parts) && parts.ValueKind == JsonValueKind.Array
            ? parts.EnumerateArray().SelectMany(static part => part.ValueKind == JsonValueKind.Object && part.TryGetProperty("items", out JsonElement items) && items.ValueKind == JsonValueKind.Array ? (IEnumerable<JsonElement>)items.EnumerateArray() : [])
                .Where(static item => Id(item) is not null)
            : [];

    /// <summary>The fact with <paramref name="id"/>, or null.</summary>
    public static JsonElement? Find(JsonElement context, string id) => Of(context).Where(item => Id(item) == id).Select(static item => (JsonElement?)item).FirstOrDefault();

    /// <summary>The fact's id, or null for an item that is none.</summary>
    public static string? Id(JsonElement item) =>
        item.ValueKind == JsonValueKind.Object && item.TryGetProperty("id", out JsonElement id) && id.ValueKind == JsonValueKind.String ? id.GetString() : null;

    /// <summary>The bars of the one place the question is about; null for several, the whole piece and a draft's place.</summary>
    public static (int From, int To)? Place(JsonElement context) =>
        context.ValueKind == JsonValueKind.Object && context.TryGetProperty("question", out JsonElement question) ? JsonBars.Read(question) : null;
}