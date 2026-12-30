using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Actions;

/// <summary>
/// What the musician themself said for the question being answered: its words, those of the question before it (an answer to
/// «какая Тема?» names the rest), and the places it is about. A mark goes only where they named (decision record 0045,
/// section 5), and the check is here, in music-core, not in the model: «разметь мне фразы» names no place, so no boundary
/// can come of it, and neither can one come of words inside a phrase's name or of a number that counts. It stops a place
/// nobody named; the model answers for which of the named ones was meant.
/// </summary>
/// <param name="Text">As they wrote it, the question before on a line of its own.</param>
/// <param name="Numbers">The bars and phrases named by number.</param>
/// <param name="Asked">The places the question is about; none for the whole piece.</param>
internal sealed partial record MusicianSaid(string Text, NamedNumbers Numbers, IReadOnlyList<TickSpan> Asked)
{
    /// <summary>The words, with spaces for everything between them.</summary>
    public string Words { get; } = Plain(Text);

    /// <summary>No question was asked: no place is named.</summary>
    public static MusicianSaid Nothing { get; } = new("", NamedNumbers.Of(null, null), []);

    /// <summary>What was said with the question <paramref name="question"/> about <paramref name="asked"/>, <paramref name="before"/> it in the conversation.</summary>
    public static MusicianSaid Of(string? question, string? before, IReadOnlyList<TickSpan> asked) => new($"{before}\n{question}", NamedNumbers.Of(question, before), asked);

    /// <summary>Why nothing may be marked at <paramref name="place"/>, which nobody named; null when the musician did.</summary>
    public string? PlaceRefusal(AssistantPiece piece, ActionPlace place)
    {
        (int from, int to) = piece.BarsOf(place.Span);
        bool named = Asked.Contains(place.Span)
            || (Names(piece, from, first: true) && Names(piece, to, first: false))
            || (place.Own is { } own && NamesOwn(piece, own));
        return named ? null : Unnamed(piece);
    }

    /// <summary>
    /// Why no boundary may stand at <paramref name="asked"/>, which <paramref name="at"/> is the first note from; null when
    /// the musician named a bar beside it, or a place that starts or ends there.
    /// </summary>
    public string? BoundaryRefusal(AssistantPiece piece, Tick asked, Tick at)
    {
        int before = piece.Meter.BarAt(new Tick(Math.Max(0, asked.Value - 1))).Number;
        bool named = Names(piece, before, first: false)
            || (asked < piece.Piece.End && Names(piece, piece.Meter.BarAt(asked).Number, first: true))
            || Edges(piece).Any(edge => edge == asked || edge == at);
        return named ? null : Unnamed(piece);
    }

    /// <summary>Why a mark may not be called <paramref name="name"/>; null for words the musician said, in any form, and for a label the piece has.</summary>
    public string? NameRefusal(string name, IReadOnlyList<PlaceLabel> labels, Words w) =>
        Said(name) || labels.Any(label => PlaceLabels.Same(label.Name, name))
            ? null
            : w.T(
                $"The musician did not say \"{name}\": a mark is named in their own words. Use the words they said, or ask what to write.",
                $"Музыкант не говорил «{name}»: пометка называется его словами. Возьмите слова, которые он сказал, или спросите, что написать.");

    private static string Unnamed(AssistantPiece piece) => piece.Words.T(
        "The musician did not name this place. Only they mark their piece: ask them to name the bars, and never choose the place yourself.",
        "Музыкант не называл этого места. Размечает пьесу только он: попросите назвать такты и не выбирайте место сами.");

    /// <summary>Whether <paramref name="bar"/> was said by its number, or as the start or the end of the piece.</summary>
    private bool Names(AssistantPiece piece, int bar, bool first) =>
        Numbers.Bars.Contains(bar) || (bar == piece.LastBar && Last().IsMatch(Words)) || (first && bar == piece.FirstBar && Start().IsMatch(Words));

    /// <summary>Whether the phrase, or the phrase of the part, was said by its number, by its name, as the last one, or as the one a place asked about lies in.</summary>
    private bool NamesOwn(AssistantPiece piece, OwnPlace own) =>
        Numbers.Phrases.Contains(own.Phrase.Number)
        || (own.Phrase.Number == piece.OwnPhrases.Phrases.Count && Last().IsMatch(Words))
        || Asked.Any(asked => asked.Onset >= own.Span.Onset && asked.End <= own.Span.End)
        || Said(own.Part?.Name ?? own.Phrase.Name);

    /// <summary>Where each place asked about, and each phrase, part and bookmark said by its name or number, starts and ends.</summary>
    private IEnumerable<Tick> Edges(AssistantPiece piece)
    {
        IEnumerable<OwnPlace> own = piece.OwnPhrases.Phrases.SelectMany(static phrase => phrase.Parts.Select(part => new OwnPlace(phrase, part)).Prepend(new OwnPlace(phrase, null)));
        IEnumerable<TickSpan> named = own.Where(place => NamesOwn(piece, place)).Select(static place => place.Span)
            .Concat((piece.Project?.Bookmarks ?? []).Where(bookmark => Said(bookmark.Title)).Select(static bookmark => bookmark.Span));
        return named.Concat(Asked).SelectMany(static span => new[] { span.Onset, span.End });
    }

    private bool Said(string? name) => name is not null && WordForms.Has(Words, Plain(name));

    internal static string Plain(string text) => Between().Replace(text, " ");

    /// <summary>The words for the last of something, or its end.</summary>
    [GeneratedRegex(@"\b(?:последн\w+|конец|конц(?:а|е|у|ом)|last|end|final)\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex Last();

    /// <summary>The words for where the piece begins.</summary>
    [GeneratedRegex(@"\b(?:начал(?:о|а|е|у|ом)|затакт\w*|beginning|start|pickup|upbeat)\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex Start();

    [GeneratedRegex(@"[^\p{L}\p{N}]+", RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex Between();
}