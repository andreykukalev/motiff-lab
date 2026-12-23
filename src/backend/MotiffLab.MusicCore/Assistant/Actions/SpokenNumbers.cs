using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;

namespace MotiffLab.MusicCore.Assistant.Actions;

/// <summary>
/// The numbers a musician says in words of either language, written in digits, so that one set of rules
/// (<see cref="Context.NumberedPlaces"/>) reads which of them name a place: «с пятого по восьмой» is «с 5-й по 8-й»,
/// «четыре такта» «4 такта». Only a number's own forms are read: «тризвучие» holds no three.
/// </summary>
internal static partial class SpokenNumbers
{
    private const string OrdinalEnd = "(?:ый|ой|ая|ое|ые|ого|ому|ым|ом|ую|ых|ыми)";

    /// <summary>A number's forms: those that count, and those that say which one («пять», «пятый»).</summary>
    private static readonly (Regex Counts, Regex Orders, int Value)[] s_numbers =
    [
        Number(1, "один|одна|одно|одного|одному|одним|одном|одной|одну|one", $"перв{OrdinalEnd}|first"),
        Number(2, "два|две|двух|двум|двумя|two", $"втор{OrdinalEnd}|second"),
        Number(3, "три|трех|трем|тремя|three", "трет(?:ий|ья|ье|ьи|ьего|ьему|ьим|ьем|ью|ьей|ьих|ьими)|third"),
        Number(4, "четыре|четырех|четырем|четырьмя|four", $"четверт{OrdinalEnd}|fourth"),
        Number(5, "пят(?:ь|и|ью)|five", $"пят{OrdinalEnd}|fifth"),
        Number(6, "шест(?:ь|и|ью)|six", $"шест{OrdinalEnd}|sixth"),
        Number(7, "сем(?:ь|и|ью)|seven", $"седьм{OrdinalEnd}|seventh"),
        Number(8, "восемь|восьми|восемью|восьмью|eight", $"восьм{OrdinalEnd}|eighth"),
        Number(9, "девят(?:ь|и|ью)|nine", $"девят{OrdinalEnd}|ninth"),
        Number(10, "десят(?:ь|и|ью)|ten", $"десят{OrdinalEnd}|tenth"),
        Teen(11, "одиннадцат", "eleven", "eleventh"),
        Teen(12, "двенадцат", "twelve", "twelfth"),
        Teen(13, "тринадцат", "thirteen", "thirteenth"),
        Teen(14, "четырнадцат", "fourteen", "fourteenth"),
        Teen(15, "пятнадцат", "fifteen", "fifteenth"),
        Teen(16, "шестнадцат", "sixteen", "sixteenth"),
        Teen(17, "семнадцат", "seventeen", "seventeenth"),
        Teen(18, "восемнадцат", "eighteen", "eighteenth"),
        Teen(19, "девятнадцат", "nineteen", "nineteenth"),
        Teen(20, "двадцат", "twenty", "twentieth"),
        Teen(30, "тридцат", "thirty", "thirtieth"),
        Number(40, "сорока?|forty", $"сороков{OrdinalEnd}|fortieth"),
        Tens(50, "пять", "пяти", "fifty", "fiftieth"),
        Tens(60, "шесть", "шести", "sixty", "sixtieth"),
        Tens(70, "семь", "семи", "seventy", "seventieth"),
        Tens(80, "восемь", "восьми", "eighty", "eightieth"),
        Number(90, "девяност[оа]|ninety", $"девяност{OrdinalEnd}|ninetieth"),
        Number(100, "ст[оа]|hundred", $"сот{OrdinalEnd}|hundredth"),
        Number(200, "двести|двухсот", "двухсотый"),
        Number(300, "триста|трехсот", "трехсотый"),
    ];

    /// <summary><paramref name="text"/> with its numbers in digits, one that says which with an ending: «двадцать первом» is «21-й».</summary>
    public static string InDigits(string text)
    {
        var digits = new StringBuilder();
        int at = 0;
        for (Match word = Word().Match(text); word.Success; word = word.NextMatch())
        {
            if (Read(word.Value) is not { } number)
            {
                continue;
            }

            int start = word.Index;
            for (Match next = word.NextMatch(); GoesOn(text, word, number, next) is { } more; next = word.NextMatch())
            {
                number = more;
                word = next;
            }

            digits.Append(text, at, start - at).Append(CultureInfo.InvariantCulture, $"{number.Value}").Append(number.Orders ? "-й" : "");
            at = word.Index + word.Length;
        }

        return digits.Append(text, at, text.Length - at).ToString();
    }

    /// <summary>A round number with the smaller one said after it, «двадцать» with «первый»; null for a number of its own: «пять, восемь».</summary>
    private static (int Value, bool Orders)? GoesOn(string text, Match word, (int Value, bool Orders) number, Match next)
    {
        int end = word.Index + word.Length;
        int room = number.Orders || number.Value % 10 != 0 || number.Value == 10 ? 0 : number.Value % 100 == 0 ? 100 : 10;
        return next.Success && text[end..next.Index] is " " or "-" && Read(next.Value) is { } more && more.Value < room
            ? (number.Value + more.Value, more.Orders)
            : null;
    }

    private static (int Value, bool Orders)? Read(string word)
    {
        string plain = word.ToLowerInvariant().Replace('ё', 'е');
        foreach ((Regex counts, Regex orders, int value) in s_numbers)
        {
            if (counts.IsMatch(plain))
            {
                return (value, false);
            }

            if (orders.IsMatch(plain))
            {
                return (value, true);
            }
        }

        return null;
    }

    private static (Regex, Regex, int) Teen(int value, string stem, string counts, string orders) => Number(value, $"{stem}(?:ь|и|ью)|{counts}", $"{stem}{OrdinalEnd}|{orders}");

    private static (Regex, Regex, int) Tens(int value, string counts, string of, string english, string orders) =>
        Number(value, $"{counts}десят|{of}десяти|{counts}юдесятью|{english}", $"{of}десят{OrdinalEnd}|{orders}");

    private static (Regex, Regex, int) Number(int value, string counts, string orders) => (Whole(counts), Whole(orders), value);

    private static Regex Whole(string forms) => new($"^(?:{forms})$", RegexOptions.CultureInvariant, TimeSpan.FromMilliseconds(Answers.AnswerMarkup.PatternLimit));

    [GeneratedRegex(@"\p{L}+", RegexOptions.CultureInvariant, Answers.AnswerMarkup.PatternLimit)]
    private static partial Regex Word();
}