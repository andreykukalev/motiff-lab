using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.MusicCore.Assistant.Answers;

/// <summary>An answer as the app may show it, and the same answer as markup, which the conversation keeps and sends back to the model.</summary>
public sealed record CheckedAnswer(AssistantAnswer Answer, string Text);

/// <summary>
/// The check every answer of the model passes before the musician sees it (decision record 0045, section 6;
/// docs/assistant-answer.md): what it says is kept whole, and only what it claims is weighed. A part marked «Из нот» that
/// links no fact becomes «Прочтение», a link to nothing becomes its words, «Приложение этого не определило» stands only
/// where that is so. It never puts another text in the answer's place and never cuts one. Pure.
/// </summary>
public static class AnswerCheck
{
    /// <summary>What a part may say the app did not determine, and the kind of fact that would tell it.</summary>
    private static readonly Dictionary<string, string> s_undetermined = new(StringComparer.Ordinal)
    {
        ["key"] = "key",
        ["chord"] = "chord",
        ["cadence"] = "cadence",
        ["return"] = "return",
        ["rhythm"] = "rhythm",
    };

    /// <summary>Headings that only call the answer an answer: they say nothing, so one that opens the answer is not kept.</summary>
    private static readonly HashSet<string> s_titles = new(["ответ", "коротко", "кратко", "answer", "short answer", "in short"], StringComparer.OrdinalIgnoreCase);

    /// <summary>The kinds a part may name as undetermined: "key", "chord", "cadence", "return", "rhythm".</summary>
    public static IReadOnlyCollection<string> UndeterminedKinds => s_undetermined.Keys;

    /// <summary>The model's <paramref name="text"/> checked against what the question's context and tools told it; null when it says nothing.</summary>
    /// <param name="results">The results of the tools run for this question.</param>
    public static CheckedAnswer? Check(string? text, JsonElement context, IReadOnlyList<ToolOutcome> results, Words words)
    {
        ArgumentNullException.ThrowIfNull(results);
        var ground = AnswerGround.Of(context, results, words);
        return Check(AnswerMarkup.Read(text ?? "", ground.Says), ground);
    }

    /// <summary>What is read of an answer, whole or as far as it is settled, checked against <paramref name="ground"/>; null when it says nothing.</summary>
    /// <param name="before">What of the answer was shown before the model called a tool: it stays as it is, and what is read here stands below it.</param>
    internal static CheckedAnswer? Check(AnswerMarkup markup, AnswerGround ground, AssistantAnswer? before = null)
    {
        AssistantAnswer answer = before is null ? Checked(markup, ground) : Continued(before, markup, ground);

        // Once a part stands below it, or did before a tool, the opening was shown and stays.
        bool line = before is null && !markup.GoesOn && answer is { Parts.Count: 0, More.Count: 0 } && answer.Inlines.All(static inline => inline.IsPlain);
        if (markup.OffSubject && line)
        {
            answer = new AssistantAnswer { OffSubject = true };
        }
        else if (markup.Done && ground.Acted && (before is null || !markup.GoesOn))
        {
            // A plain sentence that names no source is the model saying what the app says itself, unless it is what music-core refused.
            answer = line && !ground.RefusedAction && markup.Opening.Mark is null or { Plain: true } ? new AssistantAnswer { Done = true } : answer with { Done = true };
        }

        return answer is { OffSubject: false, Done: false, IsEmpty: true } ? null : new CheckedAnswer(answer, AnswerMarkupWriter.Write(answer));
    }

    private static AssistantAnswer Checked(AnswerMarkup markup, AnswerGround ground)
    {
        List<AnswerBlock> opening = Blocks(markup.Opening, ground);
        List<(MarkedPart Marked, List<AnswerBlock> Blocks)> parts = [.. markup.Parts.Select(part => (part, Blocks(part, ground)))];
        while (opening.Count == 0 && parts is [({ } first, [] or [AnswerText]), ..] && !Compares(first, ground))
        {
            // An answer that starts with a heading and a line under it at most: both open it.
            opening = [.. Titled(first, ground), .. parts[0].Blocks];
            markup.Opening.AddMark(first.Mark);
            parts.RemoveAt(0);
        }

        // Under a first heading with more, the first paragraph is the point.
        AnswerText? lead = Take(opening) ?? (opening.Count == 0 && parts.Count > 0 ? Take(parts[0].Blocks) : null);

        IReadOnlyList<AnswerPart> written = Parts(parts, ground, above: []);
        var answer = new AssistantAnswer
        {
            Lead = lead?.Paragraph ?? [],
            More = opening,
            NoComposer = markup.NoComposer && !ground.NamesComposer,
            Parts = written,
        };
        bool linksFact = answer.Lead.Concat(opening.SelectMany(static block => block.Inlines)).Any(static inline => inline.Fact is not null);
        return answer with
        {
            Sources = answer.Lead.Count + opening.Count == 0 ? [] : Sources(markup.Opening.Mark, linksFact, alone: written.Count == 0 && !markup.GoesOn, ground.Drafted),
            Facts = Facts(answer.Inlines, ground),
            Terms = Terms(answer.Inlines, ground),
        };
    }

    /// <summary>
    /// <paramref name="before"/> as it was shown, and the parts of <paramref name="markup"/> below it. What stands there
    /// before the first heading is a part without one: the part above it was shown and no longer grows.
    /// </summary>
    private static AssistantAnswer Continued(AssistantAnswer before, AnswerMarkup markup, AnswerGround ground)
    {
        List<(MarkedPart Marked, List<AnswerBlock> Blocks)> parts = [.. markup.Parts.Prepend(markup.Opening).Select(part => (part, Blocks(part, ground)))];
        if (parts[0].Blocks.Count == 0 && !Compares(markup.Opening, ground))
        {
            parts.RemoveAt(0);
        }

        IReadOnlyList<AnswerPart> written = Parts(parts, ground, before.Parts);
        AnswerInline[] inlines = [.. written.SelectMany(static part => part.Inlines)];
        return before with
        {
            // Its line stands above the parts that are shown, so it waits for the end.
            NoComposer = before.NoComposer || (markup.NoComposer && !markup.GoesOn && !ground.NamesComposer),
            Parts = [.. before.Parts, .. written],
            Facts = [.. before.Facts.Concat(Facts(inlines, ground)).DistinctBy(ContextFacts.Id)],
            Terms = [.. before.Terms.Concat(Terms(inlines, ground)).DistinctBy(ContextFacts.Id)],
        };
    }

    private static bool Compares(MarkedPart part, AnswerGround ground) => part.Compares && ground.Compared is not null;

    /// <summary>The parts with their sources and the actions under them. A heading alone stays: it may be the conclusion, a last line in bold.</summary>
    /// <param name="above">The parts that stand above these.</param>
    private static IReadOnlyList<AnswerPart> Parts(List<(MarkedPart Marked, List<AnswerBlock> Blocks)> parts, AnswerGround ground, IReadOnlyList<AnswerPart> above) =>
        AnswerActions.Under([.. parts.Select(part => Part(part.Marked, part.Blocks, ground))], index => parts[index].Marked.Compares, ground, above);

    private static JsonElement[] Facts(IEnumerable<AnswerInline> inlines, AnswerGround ground) =>
        [.. inlines.Select(static inline => inline.Fact).OfType<string>().Distinct(StringComparer.Ordinal).Select(id => ground.Facts[id])];

    private static JsonElement[] Terms(IEnumerable<AnswerInline> inlines, AnswerGround ground) =>
        [.. inlines.Select(static inline => inline.Term).OfType<string>().Distinct(StringComparer.Ordinal).Select(id => ground.Terms[id])];

    /// <summary>The heading of an answer's first part as a paragraph of its opening; nothing for one that says nothing.</summary>
    private static AnswerText[] Titled(MarkedPart part, AnswerGround ground) =>
        !s_titles.Contains(part.Heading.TrimEnd(' ', '.', ':')) && AnswerInlines.Of(part.Heading, ground) is { Count: > 0 } words ? [new AnswerText(words)] : [];

    /// <summary>The first paragraph, taken out of <paramref name="blocks"/>; null when a table comes first or there is nothing.</summary>
    private static AnswerText? Take(List<AnswerBlock> blocks)
    {
        if (blocks is not [AnswerText first, ..])
        {
            return null;
        }

        blocks.RemoveAt(0);
        return first;
    }

    private static AnswerPart Part(MarkedPart marked, List<AnswerBlock> blocks, AnswerGround ground)
    {
        var part = new AnswerPart(AnswerInlines.Of(marked.Heading, ground), AnswerSource.Reading, blocks);
        bool linksFact = part.Inlines.Any(static inline => inline.Fact is not null);

        // A part has one source: of two, the one that claims less.
        AnswerSource source = Weighed(marked.Mark?.Sources ?? [], linksFact).DefaultIfEmpty(AnswerSource.Reading).Max();
        return part with { Source = source, Undetermined = source == AnswerSource.Reading ? Undetermined(marked.Undetermined, part, ground) : null };
    }

    /// <summary>The kind the part says the app did not determine, when it is one the app looks for and has nothing about at the part's first place.</summary>
    private static string? Undetermined(string? kind, AnswerPart part, AnswerGround ground)
    {
        if (kind is null || !s_undetermined.TryGetValue(kind, out string? fact))
        {
            return null;
        }

        AnswerPlace? place = part.Inlines.Select(static inline => inline.Bars).FirstOrDefault(static bars => bars is not null);
        return place is not null && ground.Determined(fact, place) ? null : kind;
    }

    /// <summary>
    /// The sources of the opening: with no parts under it, always at least one, unless the answer says it states nothing of
    /// the music or is about the draft just made, whose card tells what changed.
    /// </summary>
    private static AnswerSource[] Sources(SourceMark? mark, bool linksFact, bool alone, bool drafted)
    {
        AnswerSource[] sources = [.. Weighed(mark?.Sources ?? [], linksFact).Distinct().Order()];
        bool silent = !alone || (mark is { Plain: true } && !linksFact) || (mark is null && drafted);
        return sources.Length == 0 && !silent ? [AnswerSource.Reading] : sources;
    }

    /// <summary>«Из нот» stands only on a fact the app told: without a link to one it is a reading.</summary>
    private static IEnumerable<AnswerSource> Weighed(IReadOnlyList<AnswerSource> sources, bool linksFact) =>
        sources.Select(source => source == AnswerSource.Notes && !linksFact ? AnswerSource.Reading : source);

    private static List<AnswerBlock> Blocks(MarkedPart marked, AnswerGround ground)
    {
        var blocks = new List<AnswerBlock>();
        foreach (MarkedBlock block in marked.Blocks)
        {
            if (block is MarkedTable table)
            {
                blocks.Add(Table(table, ground));
            }
            else if (AnswerInlines.Of(((MarkedText)block).Text, ground) is { Count: > 0 } words)
            {
                blocks.Add(new AnswerText(words));
            }
        }

        return blocks;
    }

    /// <summary>The table with every row as long as the longest, so none loses a cell.</summary>
    private static AnswerTable Table(MarkedTable table, AnswerGround ground)
    {
        int width = table.Rows.Max(static row => row.Count);
        IReadOnlyList<AnswerInline>[] Row(IReadOnlyList<string> cells) => [.. Enumerable.Range(0, width).Select(column => column < cells.Count ? AnswerInlines.Of(cells[column], ground) : [])];
        return new AnswerTable(
            [.. Row(table.Rows[0]).Select(static cell => string.Concat(cell.Select(static inline => inline.Text)))],
            [.. table.Rows.Skip(1).Select(Row)]);
    }
}