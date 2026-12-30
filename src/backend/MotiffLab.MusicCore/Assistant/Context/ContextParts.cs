using System.Text.Json;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>
/// Every part a question's context has, in one table (decision record 0045, section 3): what leaves the device is what
/// stands here, each covered by an item of the consent's list (<see cref="AssistantConsent"/>), and nothing else.
/// </summary>
internal static class ContextParts
{
    /// <summary>The parts, layer by layer, in the order they are written.</summary>
    public static IReadOnlyList<ContextPart> All { get; } =
    [
        new PlaceNotesPart(),
        new AttachedNotesPart(),
        new NamedNotesPart(),
        new TakeNotesPart(),
        new WrittenPart(),
        new DoubtPart(),
        new PlaceFactsPart(),
        new PieceFactsPart(),
        new NamedPart(),
        new PhrasesPart(),
        new SectionsPart(),
        new ChordsPart(),
        new LabelsPart(),
        new BookmarksPart(),
        new FingersPart(),
        new CorrectionsPart(),
        new ObservationsPart(),
    ];

    /// <summary>"notes", "app", "musician".</summary>
    public static string Id(ContextLayer layer) => ToolSchema.Camel(layer.ToString());

    /// <summary>
    /// Why <paramref name="layers"/> is not what the consent to the list <paramref name="consent"/> covers, in English, or null: a
    /// layer or a part that is not in the table, stands in another layer or is not on that list. The relay's second lock behind the app's.
    /// </summary>
    public static string? Refusal(JsonElement layers, string consent)
    {
        foreach (JsonProperty layer in layers.EnumerateObject())
        {
            if (!Enum.GetValues<ContextLayer>().Any(known => Id(known) == layer.Name) || layer.Value.ValueKind != JsonValueKind.Array)
            {
                return $"The context has no layer \"{layer.Name}\".";
            }

            foreach (JsonElement part in layer.Value.EnumerateArray())
            {
                string? name = part.ValueKind == JsonValueKind.Object && part.TryGetProperty("part", out JsonElement named) && named.ValueKind == JsonValueKind.String ? named.GetString() : null;
                if (!All.Any(known => known.Name == name && Id(known.Layer) == layer.Name && AssistantConsent.Lets(consent, known.Item)))
                {
                    return $"The consent does not cover \"{name}\" in the layer \"{layer.Name}\".";
                }
            }
        }

        return null;
    }
}