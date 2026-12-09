using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Assistant.Conversation;

/// <summary>What an action under an answer does: plays bars once, opens a key on the circle of fifths, opens the piece map.</summary>
public enum AnswerActionKind
{
    Listen,
    Circle,
    Map,
}

/// <summary>An action under an answer: what it does, its button's words and what it acts on.</summary>
/// <param name="Bars">The bars <see cref="AnswerActionKind.Listen"/> plays.</param>
/// <param name="Key">The key <see cref="AnswerActionKind.Circle"/> opens.</param>
public sealed record AnswerAction(AnswerActionKind Kind, string Label, (int From, int To)? Bars = null, MusicalKey? Key = null)
{
    /// <summary>{"kind", "label", "bars"?: {"from", "to"}, "key"?: {"fifths", "mode"}}.</summary>
    public void Write(Utf8JsonWriter json)
    {
        ArgumentNullException.ThrowIfNull(json);
        json.WriteStartObject();
        json.WriteString("kind", ToolSchema.Camel(Kind.ToString()));
        json.WriteString("label", Label);
        if (Bars is { } bars)
        {
            json.WriteStartObject("bars");
            json.WriteNumber("from", bars.From);
            json.WriteNumber("to", bars.To);
            json.WriteEndObject();
        }

        if (Key is { } key)
        {
            DigestChord.WriteKey(json, key);
        }

        json.WriteEndObject();
    }
}

/// <summary>
/// The actions under an answer (the Assistant links proposal, option А, 2026-12-09): what the facts it cites lead to, by a
/// fixed rule and in the engine's words, so the player sees a next step without knowing what to ask. Cited chords and
/// places lead to listening to their bars, a cited key or chord in a key to the circle of fifths, a cited section, close,
/// key change or the piece's chords to the piece map; at most <see cref="Max"/>, each kind once. Pure: the model chooses
/// nothing here, and an answer that cites nothing has none.
/// </summary>
public static class AnswerActions
{
    /// <summary>The most actions under an answer.</summary>
    public const int Max = 3;

    /// <summary>The most chords a listen action names.</summary>
    internal const int MaxChords = 3;

    /// <summary>The most bars a listen action plays.</summary>
    internal const int MaxBars = 8;

    private static readonly HashSet<string> s_mapKinds = new(StringComparer.Ordinal) { "form", "chords", "cadence", "newMaterial", "summary", "key", "sentence" };

    /// <summary>The actions of an answer citing <paramref name="cited"/>, the facts found in <paramref name="context"/>'s digest.</summary>
    public static IReadOnlyList<AnswerAction> Of(IReadOnlyList<string> cited, JsonElement context, Words words)
    {
        ArgumentNullException.ThrowIfNull(cited);
        JsonElement[] items = [.. cited.Select(id => Item(context, id)).OfType<JsonElement>()];
        var actions = new List<AnswerAction>();
        if (Listen(items, words) is { } listen)
        {
            actions.Add(listen);
        }

        if (items.Select(KeyOf).FirstOrDefault(static key => key is not null) is { } key)
        {
            actions.Add(new AnswerAction(AnswerActionKind.Circle, words.T($"Circle of fifths: {key.NameIn(words)}", $"Квинтовый круг: {key.NameIn(words)}"), Key: key));
        }

        if (items.Any(static item => s_mapKinds.Contains(Text(item, "kind") ?? "")))
        {
            actions.Add(new AnswerAction(AnswerActionKind.Map, words.T("Open the piece map", "Открыть карту пьесы")));
        }

        return [.. actions.Take(Max)];
    }

    /// <summary>
    /// Listening to the cited chords, "Послушать Am → E" (the first <see cref="MaxChords"/> within <see cref="MaxBars"/> bars),
    /// or to the bars of the first cited place, "Послушать такты 5–8" (its first <see cref="MaxBars"/>); null without either.
    /// </summary>
    private static AnswerAction? Listen(JsonElement[] items, Words words)
    {
        (JsonElement Item, int From, int To)[] placed = [.. items.Select(item => (item, Bars(item))).Where(static item => item.Item2 is not null)
            .Select(static item => (item.item, item.Item2!.Value.From, item.Item2!.Value.To))];
        if (placed.Length == 0)
        {
            return null;
        }

        (JsonElement, int From, int To)[] chords = [.. placed.Where(static item => Text(item.Item, "kind") == "chord")];
        if (chords.Length > 0)
        {
            int first = chords[0].From;
            (JsonElement Item, int From, int To)[] heard = [.. chords.Where(chord => chord.From >= first && chord.To < first + MaxBars).Take(MaxChords)];
            int last = heard.Max(static chord => chord.To);
            string symbols = string.Join(" → ", heard.Select(static chord => Text(chord.Item, "shows") ?? "").Where(static symbol => symbol.Length > 0));
            return new AnswerAction(AnswerActionKind.Listen, words.T($"Listen: {symbols}", $"Послушать {symbols}"), (first, last));
        }

        (_, int from, int to) = placed[0];
        int end = Math.Min(to, from + MaxBars - 1);
        return new AnswerAction(AnswerActionKind.Listen, words.T($"Listen to {words.Bars(from, end)}", $"Послушать {words.Bars(from, end)}"), (from, end));
    }

    /// <summary>A key item's key, or the key of a chord item read in one.</summary>
    private static MusicalKey? KeyOf(JsonElement item)
    {
        JsonElement holder = Text(item, "kind") == "chord" && item.TryGetProperty("chord", out JsonElement chord) ? chord : item;
        return holder.TryGetProperty("key", out JsonElement key) && key.ValueKind == JsonValueKind.Object
            && key.TryGetProperty("fifths", out JsonElement fifths) && fifths.TryGetInt32(out int count) && count is >= -7 and <= 7
            ? new MusicalKey(count, Text(key, "mode") == "minor" ? KeyMode.Minor : KeyMode.Major)
            : null;
    }

    private static (int From, int To)? Bars(JsonElement item) =>
        item.TryGetProperty("bars", out JsonElement bars) && bars.ValueKind == JsonValueKind.Object
        && bars.TryGetProperty("from", out JsonElement from) && from.TryGetInt32(out int first)
        && bars.TryGetProperty("to", out JsonElement to) && to.TryGetInt32(out int last) && first <= last
            ? (first, last)
            : null;

    private static string? Text(JsonElement item, string name) =>
        item.ValueKind == JsonValueKind.Object && item.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.String ? value.GetString() : null;

    /// <summary>The digest item with <paramref name="id"/>, or null.</summary>
    private static JsonElement? Item(JsonElement context, string id)
    {
        if (context.ValueKind != JsonValueKind.Object || !context.TryGetProperty("digest", out JsonElement digest)
            || !digest.TryGetProperty("items", out JsonElement items) || items.ValueKind != JsonValueKind.Array)
        {
            return null;
        }

        foreach (JsonElement item in items.EnumerateArray())
        {
            if (string.Equals(Text(item, "id"), id, StringComparison.Ordinal))
            {
                return item;
            }
        }

        return null;
    }
}
