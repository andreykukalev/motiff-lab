using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Context;

namespace MotiffLab.MusicCore.Assistant.Actions;

/// <summary>
/// The bars a musician names for a mark without the word «такт», from words with numbers in digits: «после 20», «с 5 по 8»
/// name a place whatever is asked for. «На 60», «до 20» and a stretch alone name one only where a mark is asked for there
/// («метка на 7», «пометь 5–8», «на 20 поставь границу»): any other words may set a speed or a volume by them.
/// </summary>
internal static partial class BareNumbers
{
    /// <summary>The bars so named, none for a number that counts what follows it.</summary>
    public static IEnumerable<(int From, int To)> Bars(string said)
    {
        (int end, bool marks) = (0, false);
        foreach (Match run in Run().Matches(said))
        {
            string list = run.Groups["list"].Value;

            (string here, string after) = InOneBreath(said, run);

            // «границы на 5 и на 9»: what is asked for at the first is asked for at the second.
            marks = (marks && Joined().IsMatch(said[end..run.Index])) || Marks(said, run, here, after);
            end = run.Index + run.Length;
            bool place = run.Groups["place"].Success && !Until().IsMatch(list) && !Speed().IsMatch(here) && !Speed().IsMatch(after);
            if ((place || marks) && (NumberedPlaces.NothingCounted(said, end) || Becomes().IsMatch(said, end)))
            {
                foreach ((int from, int to) in NumberedPlaces.Numbers(list).Where(static bars => bars.From <= bars.To))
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

    /// <summary>Whether a mark is asked for at the number: in the same breath before it, or right after it when it is said first.</summary>
    private static bool Marks(string said, Match run, string here, string after)
    {
        string before = said[..run.Index];
        bool first = Opens().IsMatch(here) && Mark().IsMatch(after);
        if (run.Groups["alone"].Success)
        {
            return first || Object().IsMatch(before) || (Made().IsMatch(before) && Becomes().IsMatch(said, run.Index + run.Length));
        }

        bool played = Until().IsMatch(run.Groups["list"].Value) && Played().IsMatch(here);
        return first || played || (Mark().IsMatch(here) && !Played().IsMatch(here) && !Divides().IsMatch(here) && !Speed().IsMatch(here) && !Speed().IsMatch(after));
    }

    private const RegexOptions Options = RegexOptions.IgnoreCase | RegexOptions.CultureInvariant;

    private const string Dash = @"\s*[-\u2011–—]\s*";

    /// <summary>What marks a place, or says where a phrase is; «пометь фразы» asks for all of them, wherever they are.</summary>
    private const string Marking = @"(?:границ\w*|метк\w*|boundar\w*|(?:помет\w*|отмет\w*|подпи\w*|обознач\w*|mark|label)\b(?!\s+(?:(?:мне|все|the|my|all|me)\s+)*(?:фразы|phrases))|(?:сдела\w*|начн\w*|начин\w*|конч\w*|законч\w*|нов\w+|make|start|begin|end|new)\s+(?:(?:нов\w+|a|the|new)\s+)*(?:фраз[ауые]|phrase))\b";

    /// <summary>A number or a list after a preposition, or a list that starts with a stretch and has none.</summary>
    [GeneratedRegex(@"(?:\b(?:(?<place>после|перед|между|с|со|от|before|after|between|from)|на|в|во|до|к|on|in|into|at|to|until|till)\s+(?:the\s+)?|(?<![\w.,:/\u2011–—-])(?<alone>)(?=\d{1,4}" + Dash + @"\d))(?<list>" + NumberedPlaces.List + @")(?![\w/%]|:\d)", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Run();

    /// <summary>«с 60 до 80» may be a speed; «с 5 по 8» is a place.</summary>
    [GeneratedRegex(@"\b(?:до|to|through|thru)\b", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Until();

    [GeneratedRegex(@"^\s*(?:,\s*)?(?:(?:и|или|and|or)\s*)?$", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Joined();

    /// <summary>Where one request ends and another begins.</summary>
    [GeneratedRegex(@"[.,;:!?]|\b(?:и|а|но|and|but|then)\b", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Breath();

    /// <summary>Nothing said yet but a word that only leads in.</summary>
    [GeneratedRegex(@"^\s*(?:(?:теперь|потом|затем|еще|ещё|пожалуйста|now|also|please)\s*)*$", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Opens();

    [GeneratedRegex(@"\b" + Marking, Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Mark();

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

    /// <summary>What takes a speed, whatever stands before the number.</summary>
    [GeneratedRegex(@"\b(?:(?:по)?(?:медленнее|быстрее)|замедл\w*|ускор\w*|скорост\w*|темп\w*|метроном\w*|slower|faster|slow|speed|tempo|metronome|bpm)\b", Options, AnswerMarkup.PatternLimit)]
    private static partial Regex Speed();
}