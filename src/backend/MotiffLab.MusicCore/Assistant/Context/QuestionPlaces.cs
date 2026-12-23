using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>
/// The places a question names in its own words («Чем это отличается от 17–20?», «сравни с фразой 2»), whose notes go with
/// it (Andrei's answers of 2026-12-22): bars by number (<see cref="NumberedPlaces"/>), the musician's phrases and parts by number or name, bookmarks by
/// title. Counted apart from the place asked about, together at most <see cref="MotifSelection.MaxBars"/> bars; more is
/// not cut, but told as too long, so the musician is asked for a shorter place. Pure: the same words name the same bars.
/// </summary>
public sealed record QuestionPlaces
{
    private QuestionPlaces(IReadOnlySet<int> bars) => Bars = bars;

    public static QuestionPlaces None { get; } = new(new HashSet<int>());

    /// <summary>The bars named that the place asked about does not hold.</summary>
    public IReadOnlySet<int> Bars { get; }

    /// <summary>Whether they are more than go with one question.</summary>
    public bool TooLong => Bars.Count > MotifSelection.MaxBars;

    /// <summary>The bars as stretches, in order.</summary>
    internal IReadOnlyList<(int First, int Last)> Stretches => Words.Runs([.. Bars.Order()]);

    /// <summary>The places <paramref name="question"/> names in <paramref name="piece"/>, less the bars of <paramref name="place"/>, the one asked about.</summary>
    internal static QuestionPlaces Of(string? question, AssistantPiece piece, (int From, int To)? place)
    {
        if (string.IsNullOrWhiteSpace(question))
        {
            return None;
        }

        (IReadOnlyList<(PlaceNumber Number, bool Phrase)> phrases, string rest) = NumberedPlaces.Phrases(question);
        List<(int From, int To)> places = [.. InPhrases(phrases, piece), .. ByName(question, piece), .. NumberedPlaces.BarsAndStretches(rest)];
        var named = new HashSet<int>();
        foreach ((int from, int to) in places)
        {
            if (from >= piece.FirstBar && to <= piece.LastBar)
            {
                named.UnionWith(Enumerable.Range(from, to - from + 1));
            }
        }

        named.RemoveWhere(bar => place is { } asked && bar >= asked.From && bar <= asked.To);
        return named.Count == 0 ? None : new QuestionPlaces(named);
    }

    /// <summary>The musician's phrases and parts named by number: «фраза 2», «части 2а и 2б», "phrases 1–3"; a part is named only with its letter.</summary>
    private static IEnumerable<(int From, int To)> InPhrases(IReadOnlyList<(PlaceNumber Number, bool Phrase)> places, AssistantPiece piece)
    {
        foreach ((PlaceNumber number, bool named) in places)
        {
            foreach (OwnPhrase phrase in piece.OwnPhrases.Phrases.Where(phrase => phrase.Number >= number.From && phrase.Number <= number.To))
            {
                if (number.Letter.Length == 0 && named)
                {
                    yield return piece.BarsOf(phrase.Span);
                }
                else if (phrase.Parts.FirstOrDefault(part => IsNamed(part, number.Letter)) is { } part)
                {
                    yield return piece.BarsOf(part.Span);
                }
            }
        }
    }

    private static bool IsNamed(OwnPart part, string letter) =>
        string.Equals(OwnPhrases.Letter(part.Index, russian: true), letter, StringComparison.OrdinalIgnoreCase)
        || string.Equals(OwnPhrases.Letter(part.Index, russian: false), letter, StringComparison.OrdinalIgnoreCase);

    /// <summary>The phrases, parts and bookmarks whose own name stands in the question as the musician wrote it.</summary>
    private static IEnumerable<(int From, int To)> ByName(string question, AssistantPiece piece) =>
        piece.OwnPhrases.Phrases
            .SelectMany(static phrase => phrase.Parts.Select(static part => (part.Name, part.Span)).Prepend((phrase.Name, phrase.Span)))
            .Concat((piece.Project?.Bookmarks ?? []).Select(static bookmark => ((string?)bookmark.Title, bookmark.Span)))
            .Where(place => place.Item1 is { } name && Holds(question, name))
            .Select(place => piece.BarsOf(place.Item2));

    /// <summary>Whether <paramref name="name"/> stands in <paramref name="question"/> as whole words, in any case.</summary>
    private static bool Holds(string question, string name)
    {
        for (int at = question.IndexOf(name, StringComparison.OrdinalIgnoreCase); at >= 0; at = question.IndexOf(name, at + 1, StringComparison.OrdinalIgnoreCase))
        {
            int end = at + name.Length;
            if ((at == 0 || !char.IsLetterOrDigit(question[at - 1])) && (end == question.Length || !char.IsLetterOrDigit(question[end])))
            {
                return true;
            }
        }

        return false;
    }
}