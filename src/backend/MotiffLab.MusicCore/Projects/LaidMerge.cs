using System.Globalization;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// What lies in the piece with none over another, the musician's phrases and the trials left standing (project file 28),
/// merged from two copies against the one both last agreed on (0026 S4, S5; docs/project-file.md, "Version 28"). Each is
/// known by the tick it starts at: one set, changed or taken away on one side takes that side's, and one changed on one
/// side stays though the other took it away; changed on both, and one of the other copy's that would lie over one of
/// <c>mine</c>, stays mine and is recorded, so the other copy is kept beside and nothing the musician set is lost silently. Pure.
/// </summary>
/// <remarks>
/// A phrase's name and its parts merge in the file, each by its tick, as the two copies are answered back here: they go
/// with their phrase. A copy that took a phrase away says nothing of the name and the parts of one that stays, and of a
/// phrase of <c>theirs</c> with no room none comes into one of mine.
/// </remarks>
internal static class LaidMerge
{
    /// <summary>
    /// <paramref name="merged"/>, as far as the merge has come, with the phrases and the trials of both copies, and the two
    /// copies as the rest of the file is merged from; what of <paramref name="theirs"/> had no room is in <paramref name="conflicts"/>.
    /// </summary>
    public static (Project Merged, Project Mine, Project Theirs) Merged(Project merged, Project mine, Project theirs, Project? before, List<MergeConflict> conflicts)
    {
        ArgumentNullException.ThrowIfNull(merged);
        ArgumentNullException.ThrowIfNull(mine);
        ArgumentNullException.ThrowIfNull(theirs);
        ArgumentNullException.ThrowIfNull(conflicts);
        (List<OwnPhrase> phrases, List<OwnPhrase> lost) = Laid(Each(mine.Phrases), Each(theirs.Phrases), Each(before?.Phrases), static phrase => phrase.Span, static phrase => phrase.Span);
        (List<PlaceTrial> tries, List<PlaceTrial> noRoom) = Laid(mine.Tries, theirs.Tries, before?.Tries ?? [], static trial => trial.Span, static trial => trial);
        conflicts.AddRange(lost.Select(static phrase => Conflict(MergeRules.PhraseSpansPath, phrase.Span)));
        conflicts.AddRange(noRoom.Select(static trial => Conflict(MergeRules.TriesPath, trial.Span)));

        OwnPhrases At(Tick tick, OwnPhrases copy) =>
            before is not null && phrases.Exists(kept => kept.Span.Contains(tick)) && !copy.Spans.Any(span => span.Contains(tick)) ? before.Phrases : copy;
        OwnPhrases ours = Worded(mine.Phrases, tick => At(tick, mine.Phrases), before?.Phrases);
        OwnPhrases others = Worded(theirs.Phrases, tick => lost.Exists(each => each.Span.Contains(tick)) ? ours : At(tick, theirs.Phrases), before?.Phrases, ours);
        // The last goes on to the piece's end where the copy it is from says so.
        bool Closed(OwnPhrases copy) => copy.ToEnd && phrases.Count > 0 && phrases[^1].Span == copy.Spans[^1];
        return (
            merged with
            {
                Phrases = OwnPhrases.Of(phrases.Select(static phrase => phrase.Span), ours.Cuts, ours.Names, ours.PartNames, ours.Remembered, Closed(mine.Phrases) || Closed(theirs.Phrases)),
                Tries = tries,
            },
            mine with { Phrases = ours },
            theirs with { Phrases = others });
    }

    /// <summary>The phrases as they are compared: a number is counted, so it is no change.</summary>
    private static OwnPhrase[] Each(OwnPhrases? phrases) => [.. (phrases?.Phrases ?? []).Select(static phrase => phrase with { Number = 0 })];

    private static MergeConflict Conflict(string path, TickSpan lost) => new(path, lost.Onset.Value.ToString(CultureInfo.InvariantCulture));

    /// <summary>
    /// <paramref name="copy"/> with the parts' boundaries and the names <paramref name="by"/> says of each tick:
    /// <paramref name="copy"/>'s own or those of one of the <paramref name="others"/>.
    /// </summary>
    private static OwnPhrases Worded(OwnPhrases copy, Func<Tick, OwnPhrases> by, params OwnPhrases?[] others)
    {
        OwnPhrases[] sources = [.. others.OfType<OwnPhrases>().Append(copy).Distinct()];
        IEnumerable<T> Of<T>(Func<OwnPhrases, IReadOnlyList<T>> list, Func<T, Tick> at) => sources.SelectMany(source => list(source).Where(each => by(at(each)).Equals(source)));
        return OwnPhrases.Of(copy.Spans, Of(static each => each.Cuts, static cut => cut), Of(static each => each.Names, static name => name.At), Of(static each => each.PartNames, static name => name.At), copy.Remembered, copy.ToEnd);
    }

    /// <summary>
    /// What lies of the two copies, in time order, and what of <paramref name="theirs"/> gave way. <paramref name="same"/>
    /// is what of one two copies must have alike for no conflict: the rest merges elsewhere.
    /// </summary>
    private static (List<T> Kept, List<T> Lost) Laid<T, TSame>(IReadOnlyList<T> mine, IReadOnlyList<T> theirs, IReadOnlyList<T> before, Func<T, TickSpan> span, Func<T, TSame> same)
        where T : class
        where TSame : notnull
    {
        Tick Start(T each) => span(each).Onset;
        bool Alike(T one, T? other) => other is not null && same(one).Equals(same(other));
        List<T> lost = [];
        T Both(T one, T other, T? old)
        {
            if (Alike(one, other) || Alike(other, old))
            {
                return one;
            }

            if (Alike(one, old))
            {
                return other;
            }

            lost.Add(other);
            return one;
        }

        Dictionary<Tick, T> ours = mine.ToDictionary(Start);
        List<T> merged = ThreeWay.Merged(ours, theirs.ToDictionary(Start), before.ToDictionary(Start), Both);
        bool IsMine(T each) => Alike(each, ours.GetValueOrDefault(Start(each)));
        // One of theirs gives way to mine; where it had taken the place of my own at the same start, that one is back, and may need room too.
        while (merged.Find(other => !IsMine(other) && merged.Any(each => IsMine(each) && span(each).Overlaps(span(other)))) is { } over)
        {
            merged.Remove(over);
            lost.Add(over);
            if (ours.TryGetValue(Start(over), out T? own))
            {
                merged.Add(own);
            }
        }

        return ([.. merged.OrderBy(Start)], lost);
    }
}