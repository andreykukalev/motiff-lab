using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>Where the app's version of the sections parts from the musician's (canvas VP-11): only the difference is told.</summary>
/// <param name="Own">The musician's section that starts elsewhere; null where they have none for the app's.</param>
internal sealed record SectionDifference(GuessedSection Guess, OwnSection? Own)
{
    /// <summary>Starts farther apart than this many bars are not one start read two ways: half of the shortest section the app tells.</summary>
    private const int NearBars = 4;

    /// <summary>The differences in time order. Each of the app's sections is held against the musician's that starts nearest, each of theirs once.</summary>
    public static IReadOnlyList<SectionDifference> Of(IReadOnlyList<GuessedSection> guess, IReadOnlyList<OwnSection> own, MeterMap meter)
    {
        var free = own.ToList();
        var met = new Dictionary<GuessedSection, OwnSection>();
        foreach ((GuessedSection section, OwnSection theirs) in guess
            .SelectMany(section => own.Select(theirs => (Section: section, Theirs: theirs)))
            .Where(pair => Math.Abs(meter.BarAt(pair.Section.Span.Onset).Number - meter.BarAt(pair.Theirs.Span.Onset).Number) <= NearBars)
            .OrderBy(static pair => Math.Abs(pair.Section.Span.Onset.Value - pair.Theirs.Span.Onset.Value)))
        {
            if (!met.ContainsKey(section) && free.Remove(theirs))
            {
                met.Add(section, theirs);
            }
        }

        return [.. guess
            .Select(section => new SectionDifference(section, met.GetValueOrDefault(section)))
            .Where(static difference => difference.Own?.Span.Onset != difference.Guess.Span.Onset)];
    }
}