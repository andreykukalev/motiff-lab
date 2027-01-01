using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Context;

namespace MotiffLab.MusicCore.Assistant.Answers;

/// <summary>Where a term of <see cref="AnswerTerms"/> leads in the app: the Reference's tab, the piece map, or nowhere but its line.</summary>
public enum TermOpens
{
    /// <summary>Only the term's own line.</summary>
    None,

    /// <summary>The Reference's keys: the signatures, the circle of fifths and the key's card.</summary>
    Keys,

    /// <summary>A chord's card in the Reference, <see cref="AnswerTerm.Target"/> its type ("dominant7").</summary>
    Chord,

    /// <summary>A scale's card in the Reference, <see cref="AnswerTerm.Target"/> its form ("harmonicMinor").</summary>
    Scale,

    /// <summary>The Reference's explorer, <see cref="AnswerTerm.Target"/> its texture ("alberti").</summary>
    Explorer,

    /// <summary>The piece map, «Карта пьесы».</summary>
    Map,
}

/// <summary>A music term an answer may link: its id, the keys of its name and its one line, and where it leads.</summary>
public sealed record AnswerTerm(string Id, string NameKey, string LineKey, TermOpens Opens, string? Target = null)
{
    private static readonly TextLanguage[] s_languages = Enum.GetValues<TextLanguage>();

    public string Name(Words words) => words.Say(NameKey);

    public string Line(Words words) => words.Say(LineKey);

    /// <summary>
    /// Whether <paramref name="label"/> names this term, in any language and in any grammatical case
    /// (<see cref="WordForms"/>): «квинтового круга» names «квинтовый круг», «тонику» names «тоника», «тональность» does not.
    /// </summary>
    public bool IsNamedBy(string label) => s_languages.Any(language => WordForms.Is(label, Name(new Words(language))));
}

/// <summary>
/// The closed list of music terms an answer of the assistant may turn into links (the Assistant links proposal, option А,
/// 2026-12-09): an answer writes [[term.id|its words]] where it uses a term, and the app shows those words as a link to the
/// term's line and to where it leads (<see cref="TermOpens"/>). Only the terms listed here, with the app's own line: the model
/// links words, never writes what a link says or opens. The device sends the list in a question's context
/// (<see cref="AssistantContext"/>, "terms"), so an answer to a device that does not send it shows the words as plain text.
/// </summary>
public static class AnswerTerms
{
    /// <summary>The terms, as an answer about a piece most often uses them.</summary>
    public static IReadOnlyList<AnswerTerm> All { get; } =
    [
        new("circleOfFifths", "assistant.terms.circleOfFifths.name", "assistant.terms.circleOfFifths.line", TermOpens.Keys),
        new("keySignature", "assistant.terms.keySignature.name", "assistant.terms.keySignature.line", TermOpens.Keys),
        new("relativeKey", "assistant.terms.relativeKey.name", "assistant.terms.relativeKey.line", TermOpens.Keys),
        new("parallelKey", "assistant.terms.parallelKey.name", "assistant.terms.parallelKey.line", TermOpens.Keys),
        new("tonic", "assistant.terms.tonic.name", "assistant.terms.tonic.line", TermOpens.Keys),
        new("subdominant", "assistant.terms.subdominant.name", "assistant.terms.subdominant.line", TermOpens.Keys),
        new("dominant", "assistant.terms.dominant.name", "assistant.terms.dominant.line", TermOpens.Keys),
        new("triad", "assistant.terms.triad.name", "assistant.terms.triad.line", TermOpens.Chord, "major"),
        new("seventhChord", "assistant.terms.seventhChord.name", "assistant.terms.seventhChord.line", TermOpens.Chord, "dominant7"),
        new("dominantSeventh", "assistant.terms.dominantSeventh.name", "assistant.terms.dominantSeventh.line", TermOpens.Chord, "dominant7"),
        new("inversion", "assistant.terms.inversion.name", "assistant.terms.inversion.line", TermOpens.Chord, "major"),
        new("harmonicMinor", "assistant.terms.harmonicMinor.name", "assistant.terms.harmonicMinor.line", TermOpens.Scale, "harmonicMinor"),
        new("melodicMinor", "assistant.terms.melodicMinor.name", "assistant.terms.melodicMinor.line", TermOpens.Scale, "melodicMinor"),
        new("arpeggio", "assistant.terms.arpeggio.name", "assistant.terms.arpeggio.line", TermOpens.Explorer, "arpeggio"),
        new("albertiBass", "assistant.terms.albertiBass.name", "assistant.terms.albertiBass.line", TermOpens.Explorer, "alberti"),
        new("cadence", "assistant.terms.cadence.name", "assistant.terms.cadence.line", TermOpens.Map),
        new("modulation", "assistant.terms.modulation.name", "assistant.terms.modulation.line", TermOpens.Map),
        new("form", "assistant.terms.form.name", "assistant.terms.form.line", TermOpens.Map),
        new("motif", "assistant.terms.motif.name", "assistant.terms.motif.line", TermOpens.Map),
        new("sequence", "assistant.terms.sequence.name", "assistant.terms.sequence.line", TermOpens.None),
        new("syncopation", "assistant.terms.syncopation.name", "assistant.terms.syncopation.line", TermOpens.None),
        new("anacrusis", "assistant.terms.anacrusis.name", "assistant.terms.anacrusis.line", TermOpens.None),
        new("pedalPoint", "assistant.terms.pedalPoint.name", "assistant.terms.pedalPoint.line", TermOpens.None),
    ];

    /// <summary>The term with this id, or null.</summary>
    public static AnswerTerm? Find(string? id) => All.FirstOrDefault(term => term.Id == id);

    /// <summary>
    /// The list a question's context carries, "terms": [{"id", "name", "line", "opens", "target"?}] in the player's language.
    /// It has no "ids", so the terms are never cited as facts.
    /// </summary>
    public static void Write(Utf8JsonWriter json, Words words)
    {
        ArgumentNullException.ThrowIfNull(json);
        json.WriteStartArray("terms");
        foreach (AnswerTerm term in All)
        {
            json.WriteStartObject();
            json.WriteString("id", term.Id);
            json.WriteString("name", term.Name(words));
            json.WriteString("line", term.Line(words));
            json.WriteString("opens", ToolSchema.Camel(term.Opens.ToString()));
            if (term.Target is not null)
            {
                json.WriteString("target", term.Target);
            }

            json.WriteEndObject();
        }

        json.WriteEndArray();
    }

    /// <summary>The terms <paramref name="context"/> lists, by id: those an answer to it may link.</summary>
    internal static IReadOnlyDictionary<string, JsonElement> Offered(JsonElement context) =>
        context.ValueKind == JsonValueKind.Object && context.TryGetProperty("terms", out JsonElement terms) && terms.ValueKind == JsonValueKind.Array
            ? terms.EnumerateArray().Where(static term => ContextFacts.Id(term) is { } id && Find(id) is not null)
                .DistinctBy(static term => ContextFacts.Id(term)!).ToDictionary(static term => ContextFacts.Id(term)!, StringComparer.Ordinal)
            : new Dictionary<string, JsonElement>(StringComparer.Ordinal);
}