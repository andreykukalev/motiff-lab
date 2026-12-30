using System.Globalization;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// What lies in the piece with none over another, the musician's phrases and the trials left standing (project file 28),
/// merged from two copies against the one both last agreed on (0026 S4, S5; docs/project-file.md, "Version 28"). Each is
/// known by the tick it starts at: one set, changed or taken away on one side takes that side's; changed on both, and one
/// of the other copy's that would lie over one of <c>mine</c>, stays mine and is recorded, so the other copy is kept
/// beside and nothing the musician set is lost silently. Pure.
/// </summary>
internal static class LaidMerge
{
    /// <summary>The project with the phrases and the trials of both copies; what of <paramref name="theirs"/> had no room is in <paramref name="conflicts"/>.</summary>
    public static Project Merged(Project mine, Project theirs, Project? before, List<MergeConflict> conflicts)
    {
        ArgumentNullException.ThrowIfNull(mine);
        ArgumentNullException.ThrowIfNull(theirs);
        ArgumentNullException.ThrowIfNull(conflicts);
        return mine with
        {
            Phrases = Merged(mine.Phrases, theirs.Phrases, before?.Phrases, conflicts),
            Tries = Laid(mine.Tries, theirs.Tries, before?.Tries, static trial => trial.Span, MergeRules.TriesPath, conflicts),
        };
    }

    /// <summary>Where the phrases lie; their parts and names merge in the file, each by its tick. The last goes on to the piece's end where the copy it is from says so.</summary>
    private static OwnPhrases Merged(OwnPhrases mine, OwnPhrases theirs, OwnPhrases? before, List<MergeConflict> conflicts)
    {
        static LaidPhrase[] Each(OwnPhrases? phrases) => [.. (phrases?.Spans ?? []).Select(static span => new LaidPhrase(span))];
        List<LaidPhrase> laid = Laid(Each(mine), Each(theirs), Each(before), static phrase => phrase.Span, MergeRules.PhraseSpansPath, conflicts);
        bool Closed(OwnPhrases copy) => copy.ToEnd && laid.Count > 0 && laid[^1].Span == copy.Spans[^1];
        return OwnPhrases.Of(laid.Select(static phrase => phrase.Span), mine.Cuts, mine.Names, mine.PartNames, mine.Remembered, Closed(mine) || Closed(theirs));
    }

    private sealed record LaidPhrase(TickSpan Span);

    private static List<T> Laid<T>(IReadOnlyList<T> mine, IReadOnlyList<T> theirs, IReadOnlyList<T>? before, Func<T, TickSpan> span, string path, List<MergeConflict> conflicts)
        where T : class
    {
        Tick Start(T each) => span(each).Onset;
        void Lost(T other) => conflicts.Add(new MergeConflict(path, Start(other).Value.ToString(CultureInfo.InvariantCulture)));
        T Both(T one, T other, T? old)
        {
            if (one.Equals(other) || other.Equals(old))
            {
                return one;
            }

            if (one.Equals(old))
            {
                return other;
            }

            Lost(other);
            return one;
        }

        Dictionary<Tick, T> ours = mine.ToDictionary(Start);
        List<T> merged = ThreeWay.Merged(ours, theirs.ToDictionary(Start), (before ?? []).ToDictionary(Start), Both);
        bool IsMine(T each) => each.Equals(ours.GetValueOrDefault(Start(each)));
        // One of theirs gives way to mine; where it had taken the place of my own at the same start, that one is back, and may need room too.
        while (merged.Find(other => !IsMine(other) && merged.Any(each => IsMine(each) && span(each).Overlaps(span(other)))) is { } over)
        {
            merged.Remove(over);
            Lost(over);
            if (ours.TryGetValue(Start(over), out T? own))
            {
                merged.Add(own);
            }
        }

        return [.. merged.OrderBy(Start)];
    }
}
