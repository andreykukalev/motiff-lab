using System.Text.Json;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>The three layers of a question's context, by how far each is trusted (decision record 0045, section 3).</summary>
public enum ContextLayer
{
    /// <summary>The notes as they are now: when layers disagree they win, except where they are in doubt themselves.</summary>
    Notes,

    /// <summary>What music-core worked out from the notes, each fact as sure as its mark says.</summary>
    App,

    /// <summary>The musician's own view of the piece: used and named as theirs, never as fact.</summary>
    Musician,
}

/// <summary>
/// One kind of data a question's context holds, describing itself (decision record 0045, section 3): its name, its layer,
/// the item of the consent's list that covers it, one line that tells the model what it is, and how it writes its items
/// for the question. A later stage adds a part as one type and one line of <see cref="ContextParts.All"/>.
/// </summary>
/// <param name="name">Its name in the context, one per kind of data.</param>
/// <param name="item">The item of the consent's list that lets it go.</param>
/// <param name="about">What it is and how to read it, for the model.</param>
internal abstract class ContextPart(string name, ContextLayer layer, ConsentItem item, string about)
{
    public string Name { get; } = name;

    public ContextLayer Layer { get; } = layer;

    public ConsentItem Item { get; } = item;

    /// <summary>What the part holds for <paramref name="question"/>.</summary>
    protected abstract PartItems Of(ContextQuestion question);

    /// <summary>{"part", "about", "state": "given" or "none", "items": […], "left"?: how many more there are that are not here}.</summary>
    public void Write(Utf8JsonWriter json, ContextQuestion question)
    {
        PartItems items = Of(question);
        json.WriteStartObject();
        json.WriteString("part", Name);
        json.WriteString("about", about);
        json.WriteString("state", items.Items.Count > 0 || items.Left > 0 ? "given" : "none");
        json.WriteStartArray("items");
        foreach (Action<Utf8JsonWriter> write in items.Items)
        {
            write(json);
        }

        json.WriteEndArray();
        if (items.Left > 0)
        {
            json.WriteNumber("left", items.Left);
        }

        json.WriteEndObject();
    }

    /// <summary>An item that holds from a bar on, until the next of its kind: {"fromBar", …}.</summary>
    protected static Action<Utf8JsonWriter> FromBar(int bar, Action<Utf8JsonWriter> value) => json =>
    {
        json.WriteStartObject();
        json.WriteNumber("fromBar", bar);
        value(json);
        json.WriteEndObject();
    };
}

/// <summary>A part's items, each written as one JSON value, and how many more there are that are not here.</summary>
internal sealed record PartItems(IReadOnlyList<Action<Utf8JsonWriter>> Items, int Left = 0)
{
    /// <summary>The most items of the musician's work one part tells.</summary>
    public const int Most = 100;

    public static PartItems None { get; } = new([]);

    /// <summary>The digest's facts.</summary>
    public static PartItems Of(IEnumerable<DigestItem> facts) => new([.. facts.Select(static fact => (Action<Utf8JsonWriter>)fact.Write)]);

    /// <summary>
    /// The musician's work over the whole piece, each entry an object with its bars: all of it, or the
    /// <see cref="Most"/> entries nearest to the place asked about, in the order given.
    /// </summary>
    public static PartItems OfWork(ContextQuestion question, IEnumerable<PlacedItem> work)
    {
        PlacedItem[] all = [.. work];
        PlacedItem[] told = all.Length <= Most ? all : [.. all.Index().OrderBy(entry => question.BarsAway(entry.Item.Bars)).Take(Most).OrderBy(static entry => entry.Index).Select(static entry => entry.Item)];
        return new([.. told.Select(static entry => (Action<Utf8JsonWriter>)entry.Write)], all.Length - told.Length);
    }

    /// <summary>What the musician did to single notes: the entries in bars whose notes the question gives, and the number of the rest.</summary>
    public static PartItems OfNotes(ContextQuestion question, IEnumerable<PlacedItem> work)
    {
        PlacedItem[] all = [.. work];
        PlacedItem[] told = [.. all.Where(entry => question.GivesNotesOf(entry.Bars.From, entry.Bars.To))];
        return new([.. told.Select(static entry => (Action<Utf8JsonWriter>)entry.Write)], all.Length - told.Length);
    }
}

/// <summary>An item of the musician's work: its bars and the fields it writes after them.</summary>
internal sealed record PlacedItem((int From, int To) Bars, Action<Utf8JsonWriter> Fields)
{
    public void Write(Utf8JsonWriter json)
    {
        json.WriteStartObject();
        JsonBars.Write(json, Bars);
        Fields(json);
        json.WriteEndObject();
    }
}