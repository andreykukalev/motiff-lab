using System.Globalization;
using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// A trial left standing at a place of the piece (project file 28, "tries"; docs/project-file.md, "Version 28"), as the
/// file holds it, kept whole: where it stands, and by its names which try of which draft it is
/// (<see cref="Drafts.StandingTries"/> says whether it does stand).
/// </summary>
/// <param name="Span">Where it stands; no two of a piece lie over each other.</param>
/// <param name="Raw">Its object in the file, unchanged but for the spaces between its fields.</param>
public sealed record PlaceTrial(TickSpan Span, string Raw)
{
    /// <summary>The row <paramref name="variant"/> of the place <paramref name="place"/> of the draft <paramref name="draft"/> put at <paramref name="span"/>.</summary>
    internal static PlaceTrial Of(TickSpan span, string draft, string place, string variant, DateTimeOffset at)
    {
        using var stream = new MemoryStream();
        using (var json = new Utf8JsonWriter(stream))
        {
            json.WriteStartObject();
            json.WriteNumber("onset", span.Onset.Value);
            json.WriteNumber("duration", span.Duration);
            json.WriteString("draft", draft);
            json.WriteString("place", place);
            json.WriteString("variant", variant);
            json.WriteString("at", at.ToString("O", CultureInfo.InvariantCulture));
            json.WriteEndObject();
        }

        return new PlaceTrial(span, Encoding.UTF8.GetString(stream.ToArray()));
    }

    /// <summary>The draft, its place and the row of it that stand here; null where the file does not say them so.</summary>
    internal (string Draft, string Place, string Variant)? Named()
    {
        using var held = JsonDocument.Parse(Raw);
        string? Text(string name) => held.RootElement.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.String ? value.GetString() : null;
        return (Text("draft"), Text("place"), Text("variant")) is ({ } draft, { } place, { } variant) ? (draft, place, variant) : null;
    }
}

/// <summary>The trials left standing in the piece (project file 28).</summary>
public sealed partial record Project
{
    /// <summary>The trials in the piece's notes, in time order; none in a file before 28.</summary>
    public IReadOnlyList<PlaceTrial> Tries { get; init; } = [];

    /// <summary>The piece with <paramref name="tries"/> standing in it, in the place of any that lay over one of them.</summary>
    internal Project WithTries(IReadOnlyList<PlaceTrial> tries) => tries.Count == 0
        ? this
        : this with { Tries = [.. Tries.Where(trial => !tries.Any(each => each.Span.Overlaps(trial.Span))).Concat(tries).OrderBy(static trial => trial.Span.Onset)] };

    /// <summary>The piece without the tries <paramref name="taken"/> says: what is written is heard and shown there again.</summary>
    internal Project WithoutTries(Func<PlaceTrial, bool> taken) => Tries.Any(taken) ? this with { Tries = [.. Tries.Where(trial => !taken(trial))] } : this;
}