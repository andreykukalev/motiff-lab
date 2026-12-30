using System.Text;

namespace MotiffLab.MusicCore.Assistant.Answers;

/// <summary>
/// A checked answer written back as the markup the model writes (docs/assistant-answer.md): what the conversation keeps, so
/// the next question's model reads its earlier answer as the musician saw it, without what the check took off.
/// </summary>
internal static class AnswerMarkupWriter
{
    /// <param name="goesOn">Whether more of the answer follows, so that an opening without sources does not yet say it needs none.</param>
    public static string Write(AssistantAnswer answer, bool goesOn = false)
    {
        if (answer.OffSubject)
        {
            return "[[offSubject]]";
        }

        if (answer is { Done: true, IsEmpty: true })
        {
            return "[[done]]";
        }

        List<string> blocks = answer.Done ? ["[[done]]"] : [];
        if (answer.Lead.Count > 0)
        {
            blocks.Add(Line(answer.Lead));
        }

        blocks.AddRange(answer.More.Select(Block));
        if (answer.Sources.Count > 0)
        {
            blocks.Add($"{{{string.Join(", ", answer.Sources.Select(Name))}}}");
        }
        else if (answer.Parts.Count == 0 && !goesOn)
        {
            blocks.Add($"{{{AnswerSources.Plain}}}");
        }

        if (answer.NoComposer)
        {
            blocks.Add("[[noComposer]]");
        }

        blocks.AddRange(answer.Parts.Select(Part));
        return string.Join("\n\n", blocks);
    }

    private static string Part(AnswerPart part)
    {
        List<string> blocks = [.. part.Blocks.Select(Block)];
        if (part.Actions.Any(static action => action.Kind == AnswerActionKind.Compare))
        {
            blocks.Add("[[compare]]");
        }

        if (part.Undetermined is not null)
        {
            blocks.Add($"[[undetermined:{part.Undetermined}]]");
        }

        // A part without a heading, which goes on after a tool, has its source on a line of its own.
        return part.Heading.Count == 0
            ? string.Join("\n\n", [.. blocks, $"{{{Name(part.Source)}}}"])
            : $"## {Line(part.Heading)} {{{Name(part.Source)}}}\n{string.Join("\n\n", blocks)}";
    }

    private static string Block(AnswerBlock block) => block switch
    {
        AnswerTable table => Table(table),
        AnswerRows rows => string.Join('\n', rows.Rows.Select(static row => $"[[bars:{Bars(row.Bars)}]] {row.Text}")),
        AnswerPlaces places => string.Join(", ", places.Places.Select(static place => $"[[bars:{Bars(place)}]]")),
        _ => Line(((AnswerText)block).Paragraph),
    };

    private static string Table(AnswerTable table)
    {
        var lines = new StringBuilder(Row(table.Columns)).Append('\n').Append(Row(table.Columns.Select(static _ => "---")));
        foreach (IReadOnlyList<IReadOnlyList<AnswerInline>> row in table.Rows)
        {
            lines.Append('\n').Append(Row(row.Select(Line)));
        }

        return lines.ToString();
    }

    private static string Row(IEnumerable<string> cells) => $"|{string.Concat(cells.Select(static cell => cell.Length == 0 ? " |" : $" {cell} |"))}";

    private static string Line(IReadOnlyList<AnswerInline> inlines) => string.Concat(inlines.Select(static inline => inline switch
    {
        { Bars: { } bars } => $"[[bars:{Bars(bars)}]]",
        { Fact: { } fact } => $"[[{fact}|{inline.Text}]]",
        { Term: { } term } => $"[[term.{term}|{inline.Text}]]",
        _ => inline.Text,
    }));

    private static string Bars(AnswerPlace place)
    {
        string from = place.FromBeat is { } first ? $"{place.From}.{first}{place.FromPart}" : $"{place.From}";
        string to = place.ToBeat is { } last ? $"{place.To}.{last}{place.ToPart}" : $"{place.To}";
        return place.From == place.To && place.ToBeat is null ? from : $"{from}-{to}";
    }

    private static string Name(AnswerSource source) => ToolSchema.Camel(source.ToString());
}