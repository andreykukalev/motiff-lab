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
        TryRhythm.Dotted => Paired(before, after, first, words, static (hand, w) => w.Say("projects.tryExplained.theEvenNotesBecamePairs", ("hand", hand))),
        TryRhythm.Swing => Paired(before, after, first, words, static (hand, w) => w.Say("projects.tryExplained.theEvenNotesBecamePairsSofter", ("hand", hand))),
        TryRhythm.Straight => Paired(before, after, first, words, static (hand, w) => w.Say("projects.tryExplained.theLongAndShortNotes", ("hand", hand))),
        TryRhythm.OtherMeter => words.Say("projects.tryExplained.theSameNotesAtThe", ("meter", $"{recipe.Meter}")),
        _ => words.Say("projects.tryExplained.everyNoteIsTwiceAs", ("isLonger", recipe.Rhythm == TryRhythm.Longer), ("barsCount", after.Bars.Count), ("barsCount2", before.Bars.Count)),
    };

    private static string Paired(SourceMusic before, SourceMusic after, int first, Words words, Func<string, Words, string> became)
    {
        LaneDifference[] differences = TryLane.Differing(before, after);
        int[] bars = [.. after.Bars.Index().Where(bar => differences.Any(each => each.Span.Contains(bar.Item.Span.Onset))).Select(bar => first + bar.Index)];
        string hand = differences.Select(static each => each.Hand).Distinct().ToArray() is not [var only] ? ""
            : only == Hand.Right ? words.Say("projects.tryExplained.ofTheRightHand") : words.Say("projects.tryExplained.ofTheLeftHand");
        string where = words.Say("projects.tryExplained.in", ("barsPrepositional", words.BarsPrepositional(words.BarRuns(bars, MostRuns), bars.Length == 1)));
        string rest = bars.Length == after.Bars.Count ? "" : words.Say("projects.tryExplained.theOtherBarsKeepTheir");
        return words.Say("projects.tryExplained.theNotesAreTheSame", ("where", where), ("became", became(hand, words)), ("rest", rest));
    }

    private static string Shifted(bool earlier, SourceMusic before, Words words)
    {
        bool all = TryShift.Moving(before.Notes).Count == before.Notes.Count;
        string who = all ? words.Say("projects.tryExplained.allTheNotesSound") : words.Say("projects.tryExplained.theRightHandSounds");
        return earlier
            ? words.Say("projects.tryExplained.anEighthEarlierThePlace", ("who", who))
            : words.Say("projects.tryExplained.anEighthLaterThePlace", ("who", who));
    }
}