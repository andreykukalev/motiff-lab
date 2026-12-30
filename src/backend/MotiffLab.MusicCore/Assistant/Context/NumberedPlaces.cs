using System.Globalization;
using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Analysis;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>A number the question gives a place, or a stretch of them; a part's <paramref name="Letter"/> after it, or "".</summary>
internal readonly record struct PlaceNumber(int From, int To, string Letter);

/// <summary>
/// The numbers of a question's words that name bars, phrases and parts. An allow-list, since the notes of the bars named
/// leave the device: a number counts beside the word («такты 5 и 8», «с 17 по 20 такт», «2-я фраза») or, a stretch only,
/// after a comparing word or a preposition («от 17–20»). A number before another word is that word's («такты 5–8, 10 раз»,
/// «на долях 2–3»). When in doubt it names no place.
/// </summary>
internal static partial class NumberedPlaces
{
    private const RegexOptions Options = RegexOptions.IgnoreCase | RegexOptions.CultureInvariant;

    /// <summary>The ending of an ordinal: «17-й», «12м», "3rd".</summary>
    private const string Ordinal = @"(?:-(?:й|я|ю|е|м|го|му|ый|ой|ая|ую|ом|ым)|й|м|го|му|ом|th|st|nd|rd)(?!\w)";

    /// <summary>What ties the ends of a stretch.</summary>
    private const string Tie = @"(?:\s*[-\u2011–—]\s*|\s+(?:to|through|thru|по|до)\s+)";

    private const string Bar = @"(?:такт(?:а|у|е|ом|ы|ов|ам|ах|ами)?|bars?|measures?)\b";

    private const string Phrase = @"(?:фраз\w*|phrases?)\b";

    /// <summary>The phrases and parts by number, whether the word is «фраза» or «часть», and the question without them, so that «фразы 2–4» does not name bars too.</summary>
    public static (IReadOnlyList<(PlaceNumber Number, bool Phrase)> Places, string Left) Phrases(string question)
    {
        List<(PlaceNumber, bool)> places = [];
        string rest = TakeBefore(question, PhrasesBefore(), static match => IsOrdinal(match) ? Listed(match.Groups["list"].Value) : [], number => places.Add((number, true)));
        rest = TakeAfter(rest, PhraseWord(), (number, word) => places.Add((number, word.Groups["phrase"].Success)));
        return (places, rest);
    }

    /// <summary>A list of numbers and stretches, for a pattern of another's: «17-й», «1, 9 и 90», «с 5 по 8».</summary>
    internal const string List = @"(?>(?:(?:с|со|от|from)\s+)?\d{1,4}(?:" + Ordinal + ")?(?:(?:" + Tie + @"|\s*,\s*(?:(?:и|или|and|or)\s+)?|\s+(?:и|или|and|or)\s+)\d{1,4}(?:" + Ordinal + @")?){0,31})";

    /// <summary>The numbers and stretches of a <see cref="List"/>.</summary>
    internal static IEnumerable<(int From, int To)> Numbers(string list) => Listed(list).Select(static number => (number.From, number.To));

    /// <summary>Whether nothing the numbers before <paramref name="at"/> could count stands there: the end, a sign, or a word that begins something else («после 20 поставь границу»).</summary>
    internal static bool NothingCounted(string text, int at) => NothingElse().IsMatch(text, at) || Asks().IsMatch(text, at);

    /// <summary>
    /// The words with every address inside a bar as its bars, since a place is named and its notes go by whole bars: «4.3–8»
    /// is «4–8», «с 4.3 по 8.2» «с 4 по 8». A number with more points, a date, stays (E-edge-5).
    /// </summary>
    public static string WithoutBeats(string text) => BeatAfterBar().Replace(text, "${bar}");

    /// <summary>The bars named beside the word: «такты 5–8», «такт №12 и 14», «17 и 20 такты», "bars 3 to 6", "m. 9".</summary>
    public static IReadOnlyList<(int From, int To)> Bars(string question) => TakeBars(question).Bars;

    /// <summary>The bars named beside the word, and as bare stretches («от 17–20»).</summary>
    public static IEnumerable<(int From, int To)> BarsAndStretches(string question)
    {
        (List<(int From, int To)> bars, string rest) = TakeBars(question);
        return bars.Concat(BareStretches(rest));
    }

    private static (List<(int From, int To)> Bars, string Left) TakeBars(string question)
    {
        List<(int From, int To)> bars = [];
        void Add(PlaceNumber number) => bars.Add((Math.Min(number.From, number.To), Math.Max(number.From, number.To)));
        string rest = TakeBefore(question, BarsBefore(), match => BarsIn(match, question), Add);
        return (bars, TakeAfter(rest, BarWord(), (number, _) => Add(number)));
    }

    /// <summary>Gives <paramref name="add"/> the numbers standing before a word, and answers the text without them.</summary>
    private static string TakeBefore(string text, Regex word, Func<Match, IReadOnlyList<PlaceNumber>> read, Action<PlaceNumber> add) => word.Replace(text, match =>
    {
        IReadOnlyList<PlaceNumber> numbers = read(match);
        foreach (PlaceNumber number in numbers)
        {
            add(number);
        }

        return numbers.Count == 0 ? match.Value : "|";
    });

    /// <summary>Gives <paramref name="add"/> the numbers listed after a word, and answers the text without them.</summary>
    private static string TakeAfter(string text, Regex word, Action<PlaceNumber, Match> add)
    {
        var rest = new System.Text.StringBuilder();
        int at = 0;
        for (Match match = word.Match(text); match.Success; match = word.Match(text, Math.Max(at, match.Index + match.Length)))
        {
            (IReadOnlyList<PlaceNumber> numbers, int end) = ListAfter(text, match.Index + match.Length, match.Groups["several"].Success);
            if (numbers.Count > 0)
            {
                rest.Append(text, at, match.Index - at).Append('|');
                at = end;
            }

            foreach (PlaceNumber number in numbers)
            {
                add(number, match);
            }
        }

        return rest.Append(text, at, text.Length - at).ToString();
    }

    private static IReadOnlyList<PlaceNumber> Listed(string list) => ListAfter(list, 0, several: true).Numbers;

    /// <summary>The list that starts at <paramref name="at"/> and where it ends: before a number that belongs to the word after it.</summary>
    private static (IReadOnlyList<PlaceNumber> Numbers, int End) ListAfter(string text, int at, bool several)
    {
        List<PlaceNumber> numbers = [];
        int end = at;
        for (int next = at; Item().Match(text, next) is { Success: true } item;)
        {
            int after = item.Index + item.Length;
            (PlaceNumber? number, bool whole) = numbers.Count == 0 ? First(item, text, after, several) : (NothingElse().IsMatch(text, after) && !SinceOnly(item) ? NumberOf(item) : null, true);
            if (number is not { } named)
            {
                break;
            }

            numbers.Add(named);
            end = whole ? after : item.Groups["tie"].Index;
            if (!whole || Separator().Match(text, end) is not { Success: true } separator)
            {
                break;
            }

            next = separator.Index + separator.Length;
        }

        return (numbers, end);
    }

    /// <summary>
    /// The first number after the word, whatever word follows it («в такте 5 диссонанс»), but a count («в такте 2 доли»,
    /// «фразу 3 раза»); its stretch only where the second number is surely its end («в такте 5 — 3 ноты» names bar 5).
    /// </summary>
    private static (PlaceNumber? Number, bool Whole) First(Match item, string text, int after, bool several)
    {
        PlaceNumber number = NumberOf(item);
        bool tight = !item.Groups["tie"].Success || !item.Groups["tie"].Value.Any(char.IsWhiteSpace);
        bool since = item.Groups["since"].Success;
        bool counts = (OnesOf(number.To) switch { 1 => CountedOne(), > 1 and < 5 => CountedFew(), _ => CountedMany() }).IsMatch(text, after);
        bool sure = !counts && (NothingElse().IsMatch(text, after) || (several && !SinceOnly(item)) || (tight && !since));
        return sure ? (number, true) : tight || since ? (null, true) : (number with { To = number.From }, false);
    }

    private static bool SinceOnly(Match item) => item.Groups["since"].Success && !item.Groups["to"].Success;

    /// <summary>Whether the numbers before a word end as an ordinal does: «2-я», "12th".</summary>
    private static bool IsOrdinal(Match match) => !char.IsAsciiDigit(match.Groups["list"].Value[^1]);

    /// <summary>The number's last digit as Russian counts by it: 0 for 11 to 14.</summary>
    private static int OnesOf(int number) => number % 100 is > 10 and < 15 ? 0 : number % 10;

    private static PlaceNumber NumberOf(Match item)
    {
        int from = int.Parse(item.Groups["from"].Value, CultureInfo.InvariantCulture);
        return new(from, item.Groups["to"].Success ? int.Parse(item.Groups["to"].Value, CultureInfo.InvariantCulture) : from, item.Groups["letter"].Value);
    }

    /// <summary>
    /// The numbers before a bar word («в 12-м такте», «17 и 20 такты», «с 5 по 8 такт»), told from a count of bars («8 тактов»,
    /// «через 2 такта», "4 bars") by its form.
    /// </summary>
    private static IReadOnlyList<PlaceNumber> BarsIn(Match match, string question)
    {
        IReadOnlyList<PlaceNumber> numbers = Listed(match.Groups["list"].Value);
        string before = question[..match.Index], word = match.Groups["word"].Value.ToLowerInvariant();
        bool joined = BeforeNumber().IsMatch(before);
        if (numbers.Count == 0 || (!joined && NumberNext().IsMatch(question, match.Index + match.Length)))
        {
            return [];
        }

        bool several = numbers.Count > 1 || numbers[0].To != numbers[0].From, since = match.Groups["since"].Success;
        bool named = IsOrdinal(match) || word switch
        {
            "такт" => several || OnesOf(numbers[0].To) != 1,
            "такте" or "такту" or "тактом" or "такты" => true,
            "тактах" or "тактам" or "тактами" => several,
            "такта" => since || Genitive().IsMatch(before),
            _ => false,
        };

        // «доля 2 и 5 такт»: a number before the one of a single bar may be another word's.
        bool foreign = numbers.Count > 1 && !joined && !since && word is not ("такты" or "тактах" or "тактам" or "тактами");
        return !named ? [] : foreign ? [numbers[^1]] : numbers;
    }

    /// <summary>
    /// The stretches with no word beside them: after a comparing word or a preposition, one or a list («Сравни 5–8 и 17–20»),
    /// and not before a noun. After a stretch of something else («ноты 3–5») no more are read.
    /// </summary>
    private static IEnumerable<(int From, int To)> BareStretches(string question)
    {
        foreach (Match run in StretchRun().Matches(question))
        {
            string before = question[..run.Index];
            int after = run.Index + run.Length;
            Match intro = Intro().Match(before);
            bool compared = intro.Groups["compared"].Success;
            PlaceNumber[] stretches = [.. Stretch().Matches(run.Value).Select(NumberOf)];
            if (!intro.Success
                || OfSomethingElse().IsMatch(before[..intro.Index])
                || (intro.Groups["and"].Success && !Comparing().IsMatch(before))
                || !(NothingElse().IsMatch(question, after) || (compared && BarsNext().IsMatch(question, after)))
                || stretches.Any(static stretch => stretch.To <= stretch.From))
            {
                yield break;
            }

            foreach (PlaceNumber stretch in stretches)
            {
                yield return (stretch.From, stretch.To);
            }
        }
    }

    [GeneratedRegex(@"\b(?:(?<several>такт(?:ы|ов|ам|ах|ами)|bars|measures)\b|(?:такт(?:а|у|е|ом)?|bar|measure)\b|(?<several>mm)\.|m\.)", Options, 100)]
    private static partial Regex BarWord();

    [GeneratedRegex(@"\b(?:(?<phrase>(?<several>фраз(?:ам|ах|ами)|phrases)|фраз\w*|phrase)|(?<several>част(?:ям|ях|ями)|parts)|част(?:ь|и|ью|ей)|part)\b", Options, 100)]
    private static partial Regex PhraseWord();

    [GeneratedRegex(@"\G\s*(?:(?:№|#|no\.|номер(?:а|ом|е)?\b|numbers?\b)\s*)?(?<since>(?:с|со|от|from)\s+)?(?<from>\d{1,4})(?:(?:" + Ordinal + ")?(?:(?<tie>" + Tie + @")(?<to>\d{1,4})(?:" + Ordinal + @")?)?|(?<letter>[а-яa-z])(?!\w))(?![\w/%]|:\d)", Options, 100)]
    private static partial Regex Item();

    [GeneratedRegex(@"\G(?:\s*,\s*(?:(?:и|или|and|or)\s+)?|\s+(?:и|или|and|or|&)\s+|(?<=[а-яa-z])\s*[-\u2011–—]\s*)", Options, 100)]
    private static partial Regex Separator();

    /// <summary>After a number: the end, a sign, or a word that cannot be what it counts (a preposition, a conjunction, a verb of comparing).</summary>
    [GeneratedRegex(@"\G(?![\w%/:\u2011–—-])(?:\s*(?:$|[^\w\s%/№#])|\s+(?:и|или|а|но|с|со|от|до|из|в|во|на|по|к|ко|у|о|об|для|же|ли|не|это|как|что|чем|где|когда|если|при|перед|после|между|над|под|без|здесь|тут|там|тоже|также|\w+тся|звуч\w+|похож\w*|одинаков\w*|and|or|but|with|from|to|in|on|at|of|for|as|is|are|do|does|have|than|vs|here|there|differ\w*|sound\w*|relate\w*|compare\w*|similar|alike|the\s+same)\b)", Options, 100)]
    private static partial Regex NothingElse();

    [GeneratedRegex(@"\G\s+(?:постав\w*|помет\w*|отмет\w*|сдела\w*|раздел\w*|напиш\w*|границ\w*|метк\w*|закладк[ау]|нов\w+|начин\w*|начн\w*|конч\w*|законч\w*|заканч\w*|put|set|mark|label|bookmark|make|add|boundary|begin\w*|start\w*|end\w*)\b", Options, 100)]
    private static partial Regex Asks();

    [GeneratedRegex(@"\G\s+(?:раз|доля|times?)\b", Options, 100)]
    private static partial Regex CountedOne();

    [GeneratedRegex(@"\G\s+(?:раза|такта|доли|ноты|четверти|аккорда|удара|голоса|times)\b", Options, 100)]
    private static partial Regex CountedFew();

    [GeneratedRegex(@"\G\s+(?:раз|тактов|долей|нот|четвертей|аккордов|ударов|голосов|times)\b", Options, 100)]
    private static partial Regex CountedMany();

    [GeneratedRegex(@"(?<![\w.,:/\u2011–—-])(?<list>(?>(?<since>(?:с|со|от|from)\s+)?\d{1,4}(?:" + Ordinal + ")?(?:(?:" + Tie + @"|\s+(?:и|или|and|or)\s+)\d{1,4}(?:" + Ordinal + @")?){0,31}))\s+(?<word>" + Bar + ")", Options, 100)]
    private static partial Regex BarsBefore();

    [GeneratedRegex(@"(?<![\w.,:/\u2011–—-])(?<list>(?>(?:(?:с|со|от|from)\s+)?\d{1,4}(?:" + Ordinal + ")?(?:(?:" + Tie + @"|\s+(?:и|или|and|or)\s+)\d{1,4}(?:" + Ordinal + @")?){0,31}))\s+" + Phrase, Options, 100)]
    private static partial Regex PhrasesBefore();

    /// <summary>What may stand before a number of a bar: the start, a sign, a preposition, a conjunction or a comparing word, no noun the number may belong to.</summary>
    [GeneratedRegex(@"(?:^|[^\w\s]|\b(?:в|во|на|к|с|со|от|до|из|о|об|у|и|или|а|чем|между|после|перед|для|сравн\w*|отлич\w*|the|in|to|of|and|or|from|with|than|compare))\s*$", Options, 100)]
    private static partial Regex BeforeNumber();

    [GeneratedRegex(@"\G\s*(?:№\s*)?\d", Options, 100)]
    private static partial Regex NumberNext();

    /// <summary>The prepositions after which «4 такта» is the fourth bar: a count would be «4 тактов».</summary>
    [GeneratedRegex(@"\b(?:после|до|от|с|со|из|у|кроме|около|для|начал[ае]|кон(?:ец|ца|це))\s*$", Options, 100)]
    private static partial Regex Genitive();

    [GeneratedRegex(@"(?<![\w.,:/\u2011–—-])\d{1,4}\s*[-\u2011–—]\s*\d{1,4}(?!\d)(?:(?:\s*,\s*|\s+(?:и|или|and|or|с|со|от|до|to|with|from|vs\.?|против|than|чем)\s+)\d{1,4}\s*[-\u2011–—]\s*\d{1,4}(?!\d))*", Options, 100)]
    private static partial Regex StretchRun();

    [GeneratedRegex(@"(?<from>\d{1,4})\s*[-\u2011–—]\s*(?<to>\d{1,4})(?<letter>)", Options, 100)]
    private static partial Regex Stretch();

    /// <summary>What a bare stretch comes after: a comparing word with its preposition, a preposition alone, or «и» («это место и 17–20»).</summary>
    [GeneratedRegex(@"(?:\b(?<compared>" + ComparingWords + @")(?:\s+(?:от|с|со|на|у|и|with|from|to|and|in))?|\b(?:от|с|со|with|from)|\b(?<and>и|или|and|or))\s*$", Options, 100)]
    private static partial Regex Intro();

    [GeneratedRegex(@"(?<![\w.,:/])(?<bar>\d{1,4})\.\d{1,2}[" + BeatPart.Signs + @"]?(?![\w%]|[.,:/]\d)", Options, 100)]
    private static partial Regex BeatAfterBar();

    private const string ComparingWords = @"(?:сравн\w*|сопостав\w*|отлич\w*|различ\w*|разниц\w*|похож\w*|чем|между|против|compar\w*|differ\w*|between|than|versus|vs\.?|similar|unlike)";

    [GeneratedRegex(@"\b" + ComparingWords, Options, 100)]
    private static partial Regex Comparing();

    [GeneratedRegex(@"\G\s+(?:тактов|bars)\b", Options, 100)]
    private static partial Regex BarsNext();

    /// <summary>The words just before that make a stretch a tempo, fingers, beats or degrees all the same («темп с 60–80»).</summary>
    [GeneratedRegex(@"\b(?:темп\w*|скорост\w*|метроном\w*|bpm|tempo|speed|metronome|пал\w*|fingers?|fingering|ступен\w*|октав\w*|дол(?:я|и|ю|е|ей|ям|ях))\s*(?:\w+\s+)?$", Options, 100)]
    private static partial Regex OfSomethingElse();
}