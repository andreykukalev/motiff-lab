using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Context;

namespace MotiffLab.MusicCore.Assistant.Actions;

/// <summary>
/// The bars a musician names for a mark without the word «такт», from words with numbers in digits: «после 20» names one
/// whatever is asked for. «С 5 по 8» does where a mark, a division or playing is asked for, «на 60», «до 20» and a stretch
/// alone only where a mark is («метка на 7», «пометь 5–8», «на 20 поставь границу»): any other words may set a speed or a
/// volume by them. When in doubt none is named, and the assistant asks.
/// </summary>
internal static partial class BareNumbers
{
    /// <summary>The bars so named, none for a number that counts what follows it.</summary>
    public static IEnumerable<(int From, int To)> Bars(string said)
    {
        (int end, bool asked) = (0, false);
        foreach (Match run in Run().Matches(said))
        {
            // «границы на 5 и на 9»: what is asked for at the first is asked for at the second.
            asked = ((asked && Joined().IsMatch(said[end..run.Index])) || IsPlace(said, run)) && !Changes(said, run);
            end = run.Index + run.Length;
            if (asked && (NumberedPlaces.NothingCounted(said, end) || Becomes().IsMatch(said, end)))
            {
                foreach ((int from, int to) in NumberedPlaces.Numbers(run.Groups["list"].Value).Where(static bars => bars.From <= bars.To))
                {
                    yield return (from, to);
                }
            }
        }
    }

    /// <summary>What is said in the same breath as the number, before it and after it.</summary>
    private static (string Here, string After) InOneBreath(string said, Match run)
    {
        string before = said[..run.Index], after = said[(run.Index + run.Length)..];
        int start = Breath().Matches(before) is [.., { } last] ? last.Index + last.Length : 0;
        int stop = Breath().Match(after) is { Success: true } next ? next.Index : after.Length;
        return (before[start..], after[..stop]);
    }

    /// <summary>Whether what is asked for in the same breath takes the number for a place.</summary>
    private static bool IsPlace(string said, Match run)
    {
        (string here, string after) = InOneBreath(said, run);
        bool first = Opens().IsMatch(here) && Mark().IsMatch(after);
        if (run.Groups["alone"].Success)
        {
            string before = said[..run.Index];
            return first || Object().IsMatch(before) || (Made().IsMatch(before) && Becomes().IsMatch(said, run.Index + run.Length));
        }

        bool marks = first || (Mark().IsMatch(here) && !Played().IsMatch(here) && !Divides().IsMatch(here));
        return marks || run.Groups["beside"].Success || (run.Groups["since"].Success && StartsPlace(run, here, after));
    }

    /// <summary>Whether «с 5», «с 5 по 8» starts a place: a mark, a phrase, a division or playing is asked for, or it is said as no speed is, «с 13-го».</summary>
    private static bool StartsPlace(Match run, string here, string after) =>
        !char.IsAsciiDigit(run.Value[^1]) || Mark().IsMatch(after) || Phrase().IsMatch(here) || Played().IsMatch(here) || Divides().IsMatch(here);

    /// <summary>Whether the number is of something louder, faster or the like, or what it changes from: «с 80 на 60».</summary>
    private static bool Changes(string said, Match run)
    {
        (string here, string after) = InOneBreath(said, run);
        return Changing().IsMatch(here) || Changing().IsMatch(after) || (run.Groups["since"].Success && NewValue().IsMatch(after));
    }

    private const RegexOptions Options = RegexOptions.IgnoreCase | RegexOptions.CultureInvariant;

    private const string Dash = @"\s*[-\u2011–—]\s*";

    /// <summary>What marks a place, or says where a phrase is; «пометь фразы» asks for all of them, wherever they are.</summary>
    private const string Marking = @"(?:границ\w*|метк\w*|boundar\w*|(?:помет\w*|отмет\w*|подпи\w*|обознач\w*|mark|label)\b(?!\s+(?:(?:мне|все|the|my|all|me)\s+)*(?:фразы|phrases))|(?:начн\w*|начин\w*|конч\w*|законч\w*|нов\w+|start|begin|end|new)\s+(?:(?:нов\w+|a|the|new)\s+)*(?:фраз[ауые]|phrase))\b";

    /// <summary>A number or a list after a preposition, or a list that starts with a stretch and has none.</summary>
    [GeneratedRegex(@"(?:\b(?:(?<beside>после|перед|before|after)|(?<since>с|со|от|между|from|between)|на|в|во|до|к|on|in|into|at|to|until|till)\s+(?:the\s+)?|(?<![\w.,:/\u2011–—-])(?<alone>)(?=\d{1,4}" + Dash + @"\d))(?<list>" + NumberedPlaces.List + @")(?![\w/%]|:\d)", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Run();

    [GeneratedRegex(@"^\s+(?:на|до|to)\s+\d", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex NewValue();

    [GeneratedRegex(@"^(?:\s*,\s*(?:(?:и|или|and|or)\s+)?|\s+(?:и|или|and|or)\s+)$", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Joined();

    /// <summary>Where one request ends and another begins.</summary>
    [GeneratedRegex(@"[.,;:!?]|\b(?:и|а|но|and|but|then)\b", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Breath();

    /// <summary>Nothing said yet but a word that only leads in.</summary>
    [GeneratedRegex(@"^\s*(?:(?:теперь|потом|затем|еще|ещё|пожалуйста|now|also|please)\s*)*$", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Opens();

    [GeneratedRegex(@"\b" + Marking, Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Mark();

    /// <summary>One phrase, wherever it is said to be: «сделай фразу с 5 по 8».</summary>
    [GeneratedRegex(@"\b(?:фраз[ауые]|phrase)\b", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Phrase();

    /// <summary>What a stretch alone stands right after: a marking word, a label's quoted name, or «фразы» as a heading of the list.</summary>
    [GeneratedRegex(@"(?:\b(?:" + Marking + @"|фраз[аыу]|phrases?)(?:\s+(?:мне|место|the|for\s+me))?|\|)(?:\s*[:—–-])?\s*$", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Object();

    [GeneratedRegex(@"\b(?:сдела\w*|назов\w*|make|call)(?:\s+(?:мне|из|the))?\s*$", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Made();

    /// <summary>After a number, what its place is to be: «5–8: трудно», «5–8 как трудно», «5–8 одной фразой», "5–8 a phrase".</summary>
    [GeneratedRegex(@"\G(?::\s|\s+(?:как|as|(?:(?:1|новой|отдельной|a|new)\s+)*(?:фразой|phrase))\b)", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Becomes();

    [GeneratedRegex(@"\b(?:сыгра\w*|игра\w*|повтор\w*|выбер\w*|покаж\w*|play|repeat|loop|choose|select|show)\b", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Played();

    /// <summary>What takes a number of parts, beside a mark in the same breath.</summary>
    [GeneratedRegex(@"\b(?:раздел\w*|разбе\w*|разбить|подел\w*|размет\w*|split|divide)\b", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Divides();

    /// <summary>What a speed, a volume or a pitch is set or changed by.</summary>
    [GeneratedRegex(@"\b(?:\w{3,}ее|(?:по)?(?:тише|громче|ярче|мягче|легче|резче|выше|ниже|дольше|короче|больше|меньше|чаще|реже)|замедл\w*|ускор\w*|скорост\w*|темп\w*|метроном\w*|громкост\w*|звук\w*|убав\w*|прибав\w*|увелич\w*|уменьш\w*|подним\w*|опуст\w*|сдвин\w*|slower|faster|quieter|louder|softer|higher|lower|shorter|longer|slow|speed|tempo|metronome|bpm|volume|loudness|increase|decrease|raise|reduce|turn\s+(?:\w+\s+)?(?:up|down))\b", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Changing();
}