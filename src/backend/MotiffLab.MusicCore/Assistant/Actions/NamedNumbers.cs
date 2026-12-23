using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Context;

namespace MotiffLab.MusicCore.Assistant.Actions;

/// <summary>
/// The numbers by which the musician named bars and phrases for a mark: those beside their word, as a question's places are
/// read (<see cref="NumberedPlaces"/>), and, since nothing leaves the device by them, bars without it
/// (<see cref="BareNumbers"/>) and those said as the whole answer to what the assistant asked («вторую»). A number that
/// counts («на 4 фразы», «по четыре такта»), sets the speed or says how to divide names nothing (decision record 0045,
/// sections 4 and 5). When in doubt it names nothing, and the assistant asks.
/// </summary>
/// <param name="Bars">Where the bars named start and end.</param>
/// <param name="Phrases">The phrases' numbers.</param>
internal sealed partial record NamedNumbers(IReadOnlySet<int> Bars, IReadOnlySet<int> Phrases)
{
    /// <summary>What <paramref name="question"/> names, with the question <paramref name="before"/> it, which it may answer.</summary>
    public static NamedNumbers Of(string? question, string? before)
    {
        HashSet<int> bars = [], phrases = [];
        foreach (string said in new[] { before, question }.OfType<string>().Select(Said))
        {
            bars.UnionWith(NumberedPlaces.Bars(said).Concat(BareNumbers.Bars(said)).SelectMany(static place => new[] { place.From, place.To }));
            phrases.UnionWith(NumberedPlaces.Phrases(said).Places.Where(static place => place.Phrase || place.Number.Letter.Length > 0)
                .SelectMany(static place => Enumerable.Range(place.Number.From, Math.Max(0, place.Number.To - place.Number.From + 1))));
        }

        if (before is not null && question is not null && Answer().Match(Said(question)) is { Success: true } answer)
        {
            int[] numbers = [.. Ends(answer.Groups["list"].Value)];
            bars.UnionWith(numbers);
            phrases.UnionWith(numbers);
        }

        return new NamedNumbers(bars, phrases);
    }

    /// <summary>The words with numbers in digits and without what is quoted: a label's own words name no place.</summary>
    private static string Said(string text) => SpokenNumbers.InDigits(NumberedPlaces.WithoutBeats(Quoted().Replace(text, " | ")));

    private static IEnumerable<int> Ends(string list) => NumberedPlaces.Numbers(list).SelectMany(static place => new[] { place.From, place.To });

    private const RegexOptions Options = RegexOptions.IgnoreCase | RegexOptions.CultureInvariant;

    [GeneratedRegex("«[^»]*»|\"[^\"]*\"|“[^”]*”|„[^“]*“", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Quoted();

    [GeneratedRegex(@"^\W*(?:\p{L}{1,7}\s+)?(?:the\s+)?(?<list>" + NumberedPlaces.List + @")(?:\W+(?:пожалуйста|please))?\W*$", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Answer();
}