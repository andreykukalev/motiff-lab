using System.Globalization;
using System.Text.RegularExpressions;

namespace MotiffLab.MusicCore.Assistant.Actions;

/// <summary>
/// The numbers a musician says, in digits or in words of either language and any form: «8-го», «с пятого по восьмой»,
/// «двадцать первый», "the eighth". Read broadly, for whether a number was said at all, never for which place it names.
/// </summary>
internal static partial class SpokenNumbers
{
    /// <summary>The start every form of a number's word keeps; the longest that fits a word names it.</summary>
    private static readonly (string Start, int Value)[] s_words =
    [
        .. new (string Start, int Value)[]
        {
            ("один", 1), ("одн", 1), ("перв", 1), ("два", 2), ("две", 2), ("двух", 2), ("двум", 2), ("втор", 2), ("три", 3), ("трех", 3), ("трет", 3), ("четыр", 4), ("четверт", 4), ("пят", 5),
            ("шест", 6), ("сем", 7), ("седьм", 7), ("восем", 8), ("восьм", 8), ("девят", 9), ("десят", 10), ("одиннадцат", 11), ("двенадцат", 12), ("тринадцат", 13),
            ("четырнадцат", 14), ("пятнадцат", 15), ("шестнадцат", 16), ("семнадцат", 17), ("восемнадцат", 18), ("девятнадцат", 19), ("двадцат", 20), ("тридцат", 30),
            ("сорок", 40), ("пятьдесят", 50), ("пятидесят", 50), ("шестьдесят", 60), ("шестидесят", 60), ("семьдесят", 70), ("семидесят", 70), ("восемьдесят", 80),
            ("восьмидесят", 80), ("девяност", 90), ("сто", 100), ("сот", 100), ("двести", 200), ("двухсот", 200), ("триста", 300), ("трехсот", 300),
            ("one", 1), ("first", 1), ("two", 2), ("second", 2), ("three", 3), ("third", 3), ("four", 4), ("five", 5), ("fif", 5), ("six", 6), ("seven", 7), ("eight", 8), ("nin", 9),
            ("ten", 10), ("eleven", 11), ("twel", 12), ("thirteen", 13), ("fourteen", 14), ("fifteen", 15), ("sixteen", 16), ("seventeen", 17), ("eighteen", 18), ("nineteen", 19),
            ("twent", 20), ("thirt", 30), ("fort", 40), ("fift", 50), ("sixt", 60), ("sevent", 70), ("eighty", 80), ("eightieth", 80), ("ninet", 90), ("hundred", 100),
        }.OrderByDescending(static word => word.Start.Length),
    ];

    /// <summary>Every number said in <paramref name="text"/>; words that follow each other also as their sum («сто двадцать первый»: 100, 20, 1, 120, 21, 121).</summary>
    public static IReadOnlySet<int> In(string text)
    {
        var said = new HashSet<int>();
        List<int> run = [];
        foreach (string token in Token().Matches(text.ToLowerInvariant().Replace('ё', 'е')).Select(static match => match.Value))
        {
            if (char.IsAsciiDigit(token[0]))
            {
                said.Add(int.Parse(token, CultureInfo.InvariantCulture));
                run.Clear();
                continue;
            }

            if (s_words.FirstOrDefault(word => token.StartsWith(word.Start, StringComparison.Ordinal)) is not { Start: not null } word)
            {
                run.Clear();
                continue;
            }

            // A smaller one after a round one goes on with it: «двадцать» «первый», not «пять» «восемь».
            if (run.Count > 0 && (run[^1] < 20 || word.Value >= run[^1]))
            {
                run.Clear();
            }

            run.Add(word.Value);
            said.UnionWith(Enumerable.Range(0, run.Count).Select(from => run.Skip(from).Sum()));
        }

        return said;
    }

    [GeneratedRegex(@"[0-9]{1,4}|\p{L}+", RegexOptions.CultureInvariant, Answers.AnswerMarkup.PatternLimit)]
    private static partial Regex Token();
}