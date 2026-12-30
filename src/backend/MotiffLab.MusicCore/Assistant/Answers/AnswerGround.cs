using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.MusicCore.Assistant.Answers;

/// <summary>A draft a tool made for the question, to be heard beside the notes: the call, its place among that call's drafts, and the bars it changes.</summary>
public sealed record AnswerDraft(string Call, int Index, int From, int To);

/// <summary>
/// What an answer stands on: everything the question's context and its tools' answers told the model, read back from them.
/// An answer links only what is here (<see cref="AnswerInlines"/>), so a link never leads to what the app did not say.
/// </summary>
internal sealed class AnswerGround
{
    private AnswerGround(JsonElement context, IReadOnlyDictionary<string, JsonElement> facts, IReadOnlyList<JsonElement> drafts, Words words)
    {
        Facts = facts;
        Terms = AnswerTerms.Offered(context);
        Bars = AnswerBars.Of(context, words);
        Place = ContextFacts.Place(context);
        InDraft = OfferedTools.InDraft(context);
        NamesComposer = context.ValueKind == JsonValueKind.Object && context.TryGetProperty("composer", out JsonElement composer) && composer.ValueKind == JsonValueKind.String;
        Drafted = drafts.Count > 0;
        Words = words;
    }

    /// <summary>The facts by id, each as it was told: the context's, then those the tools read.</summary>
    public IReadOnlyDictionary<string, JsonElement> Facts { get; }

    /// <summary>The glossary terms by id.</summary>
    public IReadOnlyDictionary<string, JsonElement> Terms { get; }

    public AnswerBars Bars { get; }

    /// <summary>The bars of the one place the question is about; null for several, the whole piece and a draft's place.</summary>
    public (int From, int To)? Place { get; }

    /// <summary>Whether the question is asked in a draft's place, whose bars are its base's and not the piece's.</summary>
    public bool InDraft { get; }

    public bool NamesComposer { get; }

    /// <summary>Whether a tool made a draft or a proposal for the question.</summary>
    public bool Drafted { get; }

    /// <summary>Whether the app has a line of its own for the question: it did something, or could not and said why ("told").</summary>
    public bool Acted { get; private init; }

    /// <summary>Whether music-core refused an action: the app never heard of it, so only the model can say so.</summary>
    public bool RefusedAction { get; private init; }

    /// <summary>The last draft of notes made for the question; null without one.</summary>
    public AnswerDraft? Compared { get; private init; }

    public Words Words { get; }

    /// <param name="results">The results of the tools run for this question.</param>
    public static AnswerGround Of(JsonElement context, IReadOnlyList<ToolOutcome> results, Words words)
    {
        var facts = new Dictionary<string, JsonElement>(StringComparer.Ordinal);
        var ambiguous = new List<string>();
        foreach (JsonElement item in ContextFacts.Of(context).Concat(results.SelectMany(static result => ToolFacts(result.Content))))
        {
            string id = ContextFacts.Id(item)!;
            if (!facts.TryAdd(id, item) && Text(item, "text") is { } text && Text(facts[id], "text") is { } told && text != told)
            {
                ambiguous.Add(id);
            }
        }

        // A tool may tell the context's fact again in other fields (a draft's technique); by another text it is another fact.
        // An id told twice of different things opens neither: the link becomes its words.
        ambiguous.ForEach(id => facts.Remove(id));

        (string Call, int Index, JsonElement Draft)[] drafts = [.. results.SelectMany(static result => List(result.Content, "drafts").Select((draft, index) => (result.Id, index, draft)))];
        JsonElement[] actions = [.. results.Select(static result => result.Content).Where(static answer => Text(answer, "kind") is "act" or "mark" or "offer")];
        return new AnswerGround(context, facts, [.. drafts.Select(static draft => draft.Draft)], words)
        {
            Acted = actions.Any(ReachedApp),
            RefusedAction = actions.Any(static answer => !ReachedApp(answer)),
            Compared = drafts.Select(static draft => BarsOf(draft.Draft) is { } bars ? new AnswerDraft(draft.Call, draft.Index, bars.From, bars.To) : null).LastOrDefault(static draft => draft is not null),
        };
    }

    /// <summary>Whether anything is left of <paramref name="heading"/> once its links are read: a link to nothing alone says nothing.</summary>
    public bool Says(string heading) => AnswerInlines.Of(heading, this).Count > 0;

    /// <summary>Whether the app determined what the fact kind <paramref name="kind"/> tells, over the whole of <paramref name="place"/>.</summary>
    public bool Determined(string kind, AnswerPlace place)
    {
        (int From, int To)[] told = [.. Facts.Values.Where(fact => Text(fact, "kind") == kind && Text(fact, "certainty") != "uncertain")
            .Select(fact => JsonBars.Read(fact) ?? (kind == "key" ? Place : null)).OfType<(int, int)>()];
        return Enumerable.Range(place.From, place.To - place.From + 1).All(bar => told.Any(bars => bars.From <= bar && bar <= bars.To));
    }

    private static bool ReachedApp(JsonElement answer) => Is(answer, "ok") || Is(answer, "told");

    private static bool Is(JsonElement answer, string name) => answer.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.True;

    /// <summary>The text under <paramref name="name"/>, or null.</summary>
    public static string? Text(JsonElement item, string name) =>
        item.ValueKind == JsonValueKind.Object && item.TryGetProperty(name, out JsonElement value) && value.ValueKind == JsonValueKind.String ? value.GetString() : null;

    /// <summary>The items with an id in a tool's answer, wherever in it they stand: only those its "ids" list names are facts.</summary>
    private static IEnumerable<JsonElement> ToolFacts(JsonElement answer)
    {
        if (answer.ValueKind == JsonValueKind.Array)
        {
            return answer.EnumerateArray().SelectMany(ToolFacts);
        }

        if (answer.ValueKind != JsonValueKind.Object)
        {
            return [];
        }

        string[] ids = [.. List(answer, "ids").Where(static id => id.ValueKind == JsonValueKind.String).Select(static id => id.GetString()!)];
        return answer.EnumerateObject().SelectMany(field => ids.Length > 0 && field.Value.ValueKind == JsonValueKind.Array
            ? field.Value.EnumerateArray().Where(item => ContextFacts.Id(item) is { } id && ids.Contains(id, StringComparer.Ordinal))
            : ToolFacts(field.Value));
    }

    /// <summary>The bars a draft of notes changes, first to last; null for a proposal of a draft's place, which has no edits.</summary>
    private static (int From, int To)? BarsOf(JsonElement draft)
    {
        int[] bars = [.. List(draft, "edits").SelectMany(static edit => new[] { "before", "after" }.Select(side => Side(edit, side))).OfType<int>()];
        return bars.Length > 0 ? (bars.Min(), bars.Max()) : null;
    }

    private static int? Side(JsonElement edit, string side) =>
        edit.ValueKind == JsonValueKind.Object && edit.TryGetProperty(side, out JsonElement values) ? JsonBars.Number(values, "bar") : null;

    private static IEnumerable<JsonElement> List(JsonElement holder, string name) =>
        holder.ValueKind == JsonValueKind.Object && holder.TryGetProperty(name, out JsonElement list) && list.ValueKind == JsonValueKind.Array ? list.EnumerateArray() : [];
}