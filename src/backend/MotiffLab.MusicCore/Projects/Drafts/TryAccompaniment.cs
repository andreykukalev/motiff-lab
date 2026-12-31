using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>The patterns an accompaniment is built by (brief 4.10.6), in the order the app offers them.</summary>
public enum AccompanimentStyle
{
    /// <summary>«Буги-вуги».</summary>
    Boogie,

    /// <summary>«Страйд».</summary>
    Stride,

    /// <summary>«Альбертиев бас».</summary>
    Alberti,

    /// <summary>«Аккорды на 2 и 4».</summary>
    Backbeat,
}

/// <summary>What an accompaniment stands on in one bar: a chord, or silence.</summary>
/// <param name="Unnamed">The bar has a chord the app is too unsure of to name: silent too, and the musician is told (rule 13).</param>
internal readonly record struct AccompanimentChord(SpelledName? Root, ChordQuality Quality = ChordQuality.Major, bool Unnamed = false)
{
    public static AccompanimentChord Silence => new(null);

    /// <summary>The symbol: "Am"; empty for a silent bar.</summary>
    public string Symbol => Root is { } root ? $"{root.Letter}{ChordReference.Suffix(new ChordLabel(root.PitchClass, Quality).Type)}" : "";

    /// <summary>The chord <paramref name="semitones"/> higher, its root as <paramref name="key"/> writes it; as it is where it does not move to another key.</summary>
    public AccompanimentChord Moved(int semitones, MusicalKey key) => Root is not { } root || semitones % 12 == 0 ? this
        : this with { Root = new ChordLabel((((root.PitchClass + semitones) % 12) + 12) % 12, Quality).SpelledIn(key)[0] };

    /// <summary>"step", "alter" and "quality"; "unnamed" for a chord not named; nothing for silence.</summary>
    internal void WriteFields(Utf8JsonWriter json)
    {
        if (Root is { } root)
        {
            json.WriteNumber("step", root.Step);
            json.WriteNumber("alter", root.Alter);
            json.WriteString("quality", JsonWrite.Name(Quality));
        }
        else if (Unnamed)
        {
            json.WriteBoolean("unnamed", true);
        }
    }

    /// <summary>What <see cref="WriteFields"/> wrote; null for a root or a kind of chord there is none of.</summary>
    internal static AccompanimentChord? ReadFields(JsonElement chord)
    {
        if (!chord.TryGetProperty("step", out JsonElement step))
        {
            return new AccompanimentChord(null, Unnamed: chord.TryGetProperty("unnamed", out JsonElement unnamed) && unnamed.GetBoolean());
        }

        var root = new SpelledName(step.GetInt32(), chord.GetProperty("alter").GetInt32());
        return root is { Step: >= 0 and <= 6, Alter: >= -2 and <= 2 } && TryRecipe.Named<ChordQuality>(chord.GetProperty("quality")) is { } quality ? new AccompanimentChord(root, quality) : null;
    }
}

/// <summary>
/// The accompaniment a try is built as (brief 4.10.6, canvas B-50 to B-52), in place of the row it starts from: the
/// pattern, and a chord or silence for each bar of the place, taken from the place's harmony when it was put and changed
/// only by the musician. Its notes are <see cref="Accompaniment"/>'s; the try's other changes are laid over them.
/// </summary>
internal sealed record TryAccompaniment(AccompanimentStyle Style, IReadOnlyList<AccompanimentChord> Chords)
{
    /// <summary>The accompaniment with <paramref name="chord"/> in the bar of index <paramref name="bar"/>.</summary>
    /// <exception cref="ArgumentOutOfRangeException">No such bar.</exception>
    public TryAccompaniment With(int bar, AccompanimentChord chord)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(bar);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(bar, Chords.Count);
        return this with { Chords = [.. Chords.Select((each, index) => index == bar ? chord : each)] };
    }

    public bool Equals(TryAccompaniment? other) => other is not null && Style == other.Style && Chords.SequenceEqual(other.Chords);

    public override int GetHashCode() => HashCode.Combine(Style, Chords.Count);

    /// <summary>{"style", "chords": [{"step", "alter", "quality"}, {"unnamed": true}, {} for silence]}.</summary>
    internal void Write(Utf8JsonWriter json, string name)
    {
        json.WriteStartObject(name);
        json.WriteString("style", JsonWrite.Name(Style));
        json.WriteStartArray("chords");
        foreach (AccompanimentChord chord in Chords)
        {
            json.WriteStartObject();
            chord.WriteFields(json);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    /// <summary>What <see cref="Write"/> wrote; null for a style, a chord or a field of a later build.</summary>
    internal static TryAccompaniment? Read(JsonElement made)
    {
        if (made.EnumerateObject().Any(static field => field.Name is not ("style" or "chords")) || TryRecipe.Named<AccompanimentStyle>(made.GetProperty("style")) is not { } style)
        {
            return null;
        }

        List<AccompanimentChord> chords = [];
        foreach (JsonElement chord in made.GetProperty("chords").EnumerateArray())
        {
            if (ReadChord(chord) is not { } read)
            {
                return null;
            }

            chords.Add(read);
        }

        return new TryAccompaniment(style, chords);
    }

    private static AccompanimentChord? ReadChord(JsonElement chord) =>
        chord.EnumerateObject().Any(static field => field.Name is not ("step" or "alter" or "quality" or "unnamed")) ? null : AccompanimentChord.ReadFields(chord);
}
