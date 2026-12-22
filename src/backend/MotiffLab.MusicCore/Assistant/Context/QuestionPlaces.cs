using System.Globalization;
using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>
/// The places a question names in its own words («Чем это отличается от 17–20?», «сравни с фразой 2»), whose notes go with
/// it (Andrei's answers of 2026-12-22): bars by number, the musician's phrases and parts by number or name, bookmarks by
/// title. Counted apart from the place asked about, together at most <see cref="MotifSelection.MaxBars"/> bars; more is
/// not cut, but told as too long, so the musician is asked for a shorter place. Pure: the same words name the same bars.
/// </summary>
public sealed partial record QuestionPlaces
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

        // The numbers of phrases and parts are read first and taken out, so «фразы 2–4» does not name bars 2 to 4 too.
        List<(int From, int To)> places = [.. InPhrases(question, piece), .. ByName(question, piece), .. InBars(PhraseWords().Replace(question, " "))];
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

    /// <summary>The bars named with the word: «такты 5–8», «такт 12 и 14», «bars 3 to 6», «m. 9».</summary>
    internal static IEnumerable<(int From, int To)> NamedBars(string question) =>
        BarWords().Matches(question).SelectMany(static match => BarNumbers().Matches(match.Groups["list"].Value)).Select(Range);

    /// <summary>The bars named with the word, before it («в 12-м такте»), or as a bare stretch («от 17–20») that is no tempo, finger or share.</summary>
    private static IEnumerable<(int From, int To)> InBars(string question) =>
    [
        .. NamedBars(question),
        .. BarsBefore().Matches(question).Select(Range),
        .. BareStretch().Matches(question).Where(match => !OfSomethingElse().IsMatch(question[..match.Index])).Select(Range),
    ];

    private static (int From, int To) Range(Match number)
    {
        int from = int.Parse(number.Groups["from"].Value, CultureInfo.InvariantCulture);
        int to = number.Groups["to"].Success ? int.Parse(number.Groups["to"].Value, CultureInfo.InvariantCulture) : from;
        return (Math.Min(from, to), Math.Max(from, to));
    }

    /// <summary>The musician's phrases and parts named by number: «фраза 2», «части 2а и 2б», "phrases 1–3"; a part is named only with its letter.</summary>
    private static IEnumerable<(int From, int To)> InPhrases(string question, AssistantPiece piece)
    {
        foreach (Match match in PhraseWords().Matches(question))
        {
            foreach (Match place in PhraseNumbers().Matches(match.Groups["list"].Value))
            {
                (int first, int last) = Range(place);
                string letter = place.Groups["letter"].Value;
                foreach (OwnPhrase phrase in piece.OwnPhrases.Phrases.Where(phrase => phrase.Number >= first && phrase.Number <= last))
                {
                    if (letter.Length == 0 && match.Groups["phrase"].Success)
                    {
                        yield return piece.BarsOf(phrase.Span);
                    }
                    else if (phrase.Parts.FirstOrDefault(part => IsNamed(part, letter)) is { } part)
                    {
                        yield return piece.BarsOf(part.Span);
                    }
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

    [GeneratedRegex(@"\b(?:такт\w*|bars?|measures?|m\.)\s*(?<list>\d{1,4}(?:\s*(?:-|–|—|to|по|до|,|и|and|or|или)\s*\d{1,4})*)", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, 100)]
    private static partial Regex BarWords();

    [GeneratedRegex(@"(?<from>\d{1,4})(?:\s*(?:-|–|—|to|по|до)\s*(?<to>\d{1,4}))?", RegexOptions.CultureInvariant, 100)]
    private static partial Regex BarNumbers();

    [GeneratedRegex(@"(?<!\w)(?<from>\d{1,4})-?(?:й|м|ом|го|му|th|st|nd|rd)\s+(?:такт\w*|bar|measure)\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, 100)]
    private static partial Regex BarsBefore();

    [GeneratedRegex(@"(?<![\w.,:/–—-])(?<from>\d{1,4})\s*[-–—]\s*(?<to>\d{1,4})(?![\w/%–—-])(?!\s*(?:%|уд|bpm|beats|раз|times|мин|сек|sec|min|пал|finger|лет|год|year|процент|percent))", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, 100)]
    private static partial Regex BareStretch();

    /// <summary>The words before a bare stretch that make it a tempo, fingers or a share.</summary>
    [GeneratedRegex(@"\b(?:темп\w*|скорост\w*|метроном\w*|bpm|tempo|speed|metronome|пал\w*|fingers?|fingering)\s*(?:\w+\s+)?$", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, 100)]
    private static partial Regex OfSomethingElse();

    [GeneratedRegex(@"\b(?:(?<phrase>фраз\w*|phrases?)|част(?:ь|и|ью|ей|ям|ями|ях)|parts?)\s+(?<list>\d{1,3}[а-яa-z]?(?!\w)(?:\s*(?:-|–|—|to|по|до|,|и|and|or|или)\s*\d{1,3}[а-яa-z]?(?!\w))*)", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, 100)]
    private static partial Regex PhraseWords();

    [GeneratedRegex(@"(?<from>\d{1,3})(?:(?<letter>[а-яa-z])(?!\w)|\s*(?:-|–|—|to|по|до)\s*(?<to>\d{1,3})(?!\w))?", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, 100)]
    private static partial Regex PhraseNumbers();
}