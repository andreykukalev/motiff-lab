using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>What the rhythm of a try did to the notes, in one or two sentences under its row (canvas B-46): only what the two musics show.</summary>
internal static class TryExplained
{
    /// <summary>The runs of bars named before «ещё 2».</summary>
    private const int MostRuns = 6;

    /// <param name="before">The try without its rhythm.</param>
    /// <param name="after">The try.</param>
    /// <param name="first">The number of its first bar.</param>
    /// <returns>Null for the rhythm as written.</returns>
    public static string? Rhythm(TryRecipe recipe, SourceMusic before, SourceMusic after, int first, Words words) => recipe.Rhythm switch
    {
        TryRhythm.AsWritten => null,
        TryRhythm.Earlier or TryRhythm.Later => Shifted(recipe.Rhythm == TryRhythm.Earlier, before, words),
        TryRhythm.Dotted => Paired(before, after, first, words, static (hand, w) => w.T($"the even notes{hand} became pairs, long and short", $"ровные ноты{hand} стали парами: долгая и короткая")),
        TryRhythm.Swing => Paired(before, after, first, words, static (hand, w) => w.T($"the even notes{hand} became pairs softer than dotted: the first a little longer, the second a little shorter", $"ровные ноты{hand} стали парами мягче пунктира: первая чуть дольше, вторая чуть короче")),
        TryRhythm.Straight => Paired(before, after, first, words, static (hand, w) => w.T($"the long and short notes{hand} became even", $"долгие и короткие ноты{hand} стали ровными")),
        TryRhythm.OtherMeter => words.T($"The same notes at the same time, the bar lines stand as in {recipe.Meter}.", $"Ноты те же и в то же время, черты тактов стоят по {recipe.Meter}."),
        _ => words.T(
            $"Every note is twice as {(recipe.Rhythm == TryRhythm.Longer ? "long" : "short")}: {words.Count(after.Bars.Count, "bar", "bars", "", "", "")} instead of {before.Bars.Count}.",
            $"Каждая нота вдвое {(recipe.Rhythm == TryRhythm.Longer ? "длиннее" : "короче")}: {words.Count(after.Bars.Count, "", "", "такт", "такта", "тактов")} вместо {before.Bars.Count}."),
    };

    private static string Paired(SourceMusic before, SourceMusic after, int first, Words words, Func<string, Words, string> became)
    {
        LaneDifference[] differences = TryLane.Differing(before, after);
        int[] bars = [.. after.Bars.Index().Where(bar => differences.Any(each => each.Span.Contains(bar.Item.Span.Onset))).Select(bar => first + bar.Index)];
        string hand = differences.Select(static each => each.Hand).Distinct().ToArray() is not [var only] ? ""
            : only == Hand.Right ? words.T(" of the right hand", " правой руки") : words.T(" of the left hand", " левой руки");
        string where = $"{words.T("In", "В")} {words.BarsPrepositional(words.BarRuns(bars, MostRuns), bars.Length == 1)}";
        string rest = bars.Length == after.Bars.Count ? "" : words.T(", the other bars keep their rhythm", ", ритм остальных тактов прежний");
        return $"{where} {became(hand, words)}. {words.T("The notes are the same", "Ноты те же")}{rest}.";
    }

    private static string Shifted(bool earlier, SourceMusic before, Words words)
    {
        bool all = TryShift.Moving(before.Notes).Count == before.Notes.Count;
        string who = all ? words.T("All the notes sound", "Все ноты звучат") : words.T("The right hand sounds", "Правая рука звучит");
        return earlier
            ? words.T($"{who} an eighth earlier. The place is as long as it was: what left its start sounds at its end.", $"{who} на восьмую раньше. Место той же длины: что вышло за его начало, звучит в конце.")
            : words.T($"{who} an eighth later. The place is as long as it was: what left its end sounds at its start.", $"{who} на восьмую позже. Место той же длины: что вышло за его конец, звучит в начале.");
    }
}
