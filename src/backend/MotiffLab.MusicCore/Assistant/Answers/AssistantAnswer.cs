using System.Text.Json;

namespace MotiffLab.MusicCore.Assistant.Answers;

/// <summary>What a part of an answer rests on, the firmest first (decision record 0045, section 6).</summary>
public enum AnswerSource
{
    /// <summary>«Из нот»: facts of the app, linked by id.</summary>
    Notes,

    /// <summary>«Прочтение»: the model's own reading of the notes.</summary>
    Reading,

    /// <summary>«Общие знания»: what the model knows of the composer, style, theory, practice.</summary>
    Knowledge,
}

/// <summary>A place an answer names: bars as numbered in the notes, a pickup as 0, and the beats it names.</summary>
public sealed record AnswerPlace(int From, int To)
{
    /// <summary>The beat the place starts at; null when the answer names none.</summary>
    public int? FromBeat { get; init; }

    /// <summary>The beat it ends at; null when the answer names none.</summary>
    public int? ToBeat { get; init; }

    /// <summary>The sign of the part of <see cref="FromBeat"/> that has passed where it starts, «½» of «4.2½»; null on the beat.</summary>
    public char? FromPart { get; init; }

    /// <summary>The same of <see cref="ToBeat"/> where it ends.</summary>
    public char? ToPart { get; init; }

    /// <summary>"bars": {"from", "to", "beats"?: {"from"?, "fromPart"?, "to"?, "toPart"?}}.</summary>
    internal void Write(Utf8JsonWriter json)
    {
        json.WriteStartObject("bars");
        json.WriteNumber("from", From);
        json.WriteNumber("to", To);
        if (FromBeat is not null || ToBeat is not null)
        {
            json.WriteStartObject("beats");
            Write(json, "from", FromBeat, FromPart);
            Write(json, "to", ToBeat, ToPart);

            json.WriteEndObject();
        }

        json.WriteEndObject();
    }

    private static void Write(Utf8JsonWriter json, string name, int? beat, char? part)
    {
        if (beat is { } number)
        {
            json.WriteNumber(name, number);
        }

        if (part is { } sign)
        {
            json.WriteString($"{name}Part", $"{sign}");
        }
    }
}

/// <summary>Words of an answer with at most one link: a fact by its id, a glossary term by its id, or a place.</summary>
public sealed record AnswerInline(string Text)
{
    public string? Fact { get; init; }

    public string? Term { get; init; }

    public AnswerPlace? Bars { get; init; }

    /// <summary>Whether it is plain words.</summary>
    public bool IsPlain => Fact is null && Term is null && Bars is null;

    internal static void Write(Utf8JsonWriter json, IReadOnlyList<AnswerInline> inlines)
    {
        json.WriteStartArray();
        foreach (AnswerInline inline in inlines)
        {
            json.WriteStartObject();
            json.WriteString("text", inline.Text);
            if (inline.Fact is { } fact)
            {
                json.WriteString("fact", fact);
            }

            if (inline.Term is { } term)
            {
                json.WriteString("term", term);
            }

            inline.Bars?.Write(json);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }
}

/// <summary>A paragraph or a table.</summary>
public abstract record AnswerBlock
{
    /// <summary>Every inline of the block, in order.</summary>
    internal abstract IEnumerable<AnswerInline> Inlines { get; }

    internal abstract void Write(Utf8JsonWriter json);
}

/// <summary>One paragraph.</summary>
public sealed record AnswerText(IReadOnlyList<AnswerInline> Paragraph) : AnswerBlock
{
    internal override IEnumerable<AnswerInline> Inlines => Paragraph;

    internal override void Write(Utf8JsonWriter json)
    {
        json.WriteStartObject();
        json.WriteString("kind", "text");
        json.WritePropertyName("inlines");
        AnswerInline.Write(json, Paragraph);
        json.WriteEndObject();
    }
}

/// <summary>A table: its head, and rows each as long as it.</summary>
public sealed record AnswerTable(IReadOnlyList<string> Columns, IReadOnlyList<IReadOnlyList<IReadOnlyList<AnswerInline>>> Rows) : AnswerBlock
{
    internal override IEnumerable<AnswerInline> Inlines => Rows.SelectMany(static row => row).SelectMany(static cell => cell);

    internal override void Write(Utf8JsonWriter json)
    {
        json.WriteStartObject();
        json.WriteString("kind", "table");
        JsonWrite.Texts(json, "columns", Columns);
        json.WriteStartArray("rows");
        foreach (IReadOnlyList<IReadOnlyList<AnswerInline>> row in Rows)
        {
            json.WriteStartArray();
            foreach (IReadOnlyList<AnswerInline> cell in row)
            {
                AnswerInline.Write(json, cell);
            }

            json.WriteEndArray();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }
}

/// <summary>A row of a ready answer: bars that can be heard, and what is in them.</summary>
public sealed record AnswerRow(AnswerPlace Bars, string Text);

/// <summary>Bars with what is in them, a row each; only in a ready answer.</summary>
/// <param name="Chords">The rows say chords, which are written as chords are, not as words.</param>
public sealed record AnswerRows(IReadOnlyList<AnswerRow> Rows, bool Chords) : AnswerBlock
{
    internal override IEnumerable<AnswerInline> Inlines => [];

    internal override void Write(Utf8JsonWriter json)
    {
        json.WriteStartObject();
        json.WriteString("kind", "rows");
        json.WriteBoolean("chords", Chords);
        json.WriteStartArray("rows");
        foreach (AnswerRow row in Rows)
        {
            json.WriteStartObject();
            row.Bars.Write(json);
            json.WriteString("text", row.Text);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }
}

/// <summary>Places to go to in the notes, side by side; only in a ready answer.</summary>
public sealed record AnswerPlaces(IReadOnlyList<AnswerPlace> Places) : AnswerBlock
{
    internal override IEnumerable<AnswerInline> Inlines => [];

    internal override void Write(Utf8JsonWriter json)
    {
        json.WriteStartObject();
        json.WriteString("kind", "places");
        Write(json, Places);
        json.WriteEndObject();
    }

    /// <summary>"places": [{"bars": {"from", "to", "beats"?}}].</summary>
    internal static void Write(Utf8JsonWriter json, IReadOnlyList<AnswerPlace> places)
    {
        json.WriteStartArray("places");
        foreach (AnswerPlace place in places)
        {
            json.WriteStartObject();
            place.Write(json);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }
}

/// <summary>A part of an answer: its heading, what it rests on, its paragraphs and tables, and the actions under it.</summary>
/// <param name="Heading">The heading with its links, which the app shows as plain text (<see cref="Title"/>).</param>
public sealed record AnswerPart(IReadOnlyList<AnswerInline> Heading, AnswerSource Source, IReadOnlyList<AnswerBlock> Blocks)
{
    /// <summary>What the part states and the app did not determine («Приложение этого не определило»): one of <see cref="AnswerCheck.UndeterminedKinds"/>; null otherwise.</summary>
    public string? Undetermined { get; init; }

    public IReadOnlyList<AnswerAction> Actions { get; init; } = [];

    /// <summary>The heading as plain text.</summary>
    public string Title => string.Concat(Heading.Select(static inline => inline.Text));

    /// <summary>Every inline of the part, the heading's first.</summary>
    internal IEnumerable<AnswerInline> Inlines => Heading.Concat(Blocks.SelectMany(static block => block.Inlines));

    internal void Write(Utf8JsonWriter json)
    {
        json.WriteStartObject();
        json.WriteString("heading", Title);
        json.WriteString("source", ToolSchema.Camel(Source.ToString()));
        if (Undetermined is not null)
        {
            json.WriteString("undetermined", Undetermined);
        }

        AssistantAnswer.WriteBlocks(json, "blocks", Blocks);
        json.WriteStartArray("actions");
        foreach (AnswerAction action in Actions)
        {
            action.Write(json);
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }
}

/// <summary>
/// A checked answer of the assistant (decision record 0045, section 6; docs/assistant-answer.md): the point, then parts,
/// each with one source, or a short answer with its sources on a line. What the app draws, and never the model's markup.
/// Written by <see cref="AnswerCheck"/>, and by <see cref="Ready.ReadyAnswers"/> for the questions the app answers itself.
/// </summary>
public sealed record AssistantAnswer
{
    /// <summary>The question is not about music or this piece: the app says its own sentence and everything else is empty.</summary>
    public bool OffSubject { get; init; }

    /// <summary>The app carried out what was asked and says so in its own sentence, before anything else the answer says (decision record 0045, section 5).</summary>
    public bool Done { get; init; }

    /// <summary>The point, one paragraph.</summary>
    public IReadOnlyList<AnswerInline> Lead { get; init; } = [];

    /// <summary>What follows the point before the first part.</summary>
    public IReadOnlyList<AnswerBlock> More { get; init; } = [];

    /// <summary>What an answer without parts rests on, in the order of <see cref="AnswerSource"/>.</summary>
    public IReadOnlyList<AnswerSource> Sources { get; init; } = [];

    /// <summary>The composer is needed for the answer and the piece names none.</summary>
    public bool NoComposer { get; init; }

    public IReadOnlyList<AnswerPart> Parts { get; init; } = [];

    /// <summary>What a ready answer offers under it; none under a model's, whose parts have their own.</summary>
    public IReadOnlyList<AnswerAction> Actions { get; init; } = [];

    /// <summary>The facts the answer links, as the context or a tool result gave them.</summary>
    public IReadOnlyList<JsonElement> Facts { get; init; } = [];

    /// <summary>The glossary terms it links, as the context lists them.</summary>
    public IReadOnlyList<JsonElement> Terms { get; init; } = [];

    /// <summary>Whether it says nothing of its own.</summary>
    internal bool IsEmpty => this is { NoComposer: false, Lead.Count: 0, More.Count: 0, Parts.Count: 0 };

    /// <summary>Every inline of the answer, in reading order.</summary>
    internal IEnumerable<AnswerInline> Inlines =>
        Lead.Concat(More.SelectMany(static block => block.Inlines)).Concat(Parts.SelectMany(static part => part.Inlines));

    /// <summary>Writes the answer's object.</summary>
    public void Write(Utf8JsonWriter json)
    {
        ArgumentNullException.ThrowIfNull(json);
        json.WriteStartObject();
        if (OffSubject || Done)
        {
            json.WriteString("said", OffSubject ? "offSubject" : "done");
        }

        json.WritePropertyName("lead");
        AnswerInline.Write(json, Lead);
        WriteBlocks(json, "more", More);
        JsonWrite.Texts(json, "sources", [.. Sources.Select(static source => ToolSchema.Camel(source.ToString()))]);
        JsonWrite.Texts(json, "missing", NoComposer ? ["composer"] : []);
        json.WriteStartArray("parts");
        foreach (AnswerPart part in Parts)
        {
            part.Write(json);
        }

        json.WriteEndArray();
        if (Actions.Count > 0)
        {
            json.WriteStartArray("actions");
            foreach (AnswerAction action in Actions)
            {
                action.Write(json);
            }

            json.WriteEndArray();
        }

        WriteItems(json, "facts", Facts);
        WriteItems(json, "terms", Terms);
        json.WriteEndObject();
    }

    internal static void WriteBlocks(Utf8JsonWriter json, string name, IReadOnlyList<AnswerBlock> blocks)
    {
        json.WriteStartArray(name);
        foreach (AnswerBlock block in blocks)
        {
            block.Write(json);
        }

        json.WriteEndArray();
    }

    private static void WriteItems(Utf8JsonWriter json, string name, IReadOnlyList<JsonElement> items)
    {
        json.WriteStartArray(name);
        foreach (JsonElement item in items)
        {
            item.WriteTo(json);
        }

        json.WriteEndArray();
    }
}