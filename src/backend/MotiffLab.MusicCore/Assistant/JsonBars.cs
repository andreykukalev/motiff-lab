using System.Text.Json;

namespace MotiffLab.MusicCore.Assistant;

/// <summary>Bars as everything the assistant is told writes them.</summary>
internal static class JsonBars
{
    /// <summary>"bars": {"from", "to"}.</summary>
    public static void Write(Utf8JsonWriter json, (int From, int To) bars)
    {
        json.WriteStartObject("bars");
        json.WriteNumber("from", bars.From);
        json.WriteNumber("to", bars.To);
        json.WriteEndObject();
    }

    /// <summary>The "bars" of <paramref name="holder"/>, first to last; null when it has none.</summary>
    public static (int From, int To)? Read(JsonElement holder) =>
        holder.ValueKind == JsonValueKind.Object && holder.TryGetProperty("bars", out JsonElement bars) && bars.ValueKind == JsonValueKind.Object
        && bars.TryGetProperty("from", out JsonElement from) && from.TryGetInt32(out int first)
        && bars.TryGetProperty("to", out JsonElement to) && to.TryGetInt32(out int last) && first <= last
            ? (first, last)
            : null;
}