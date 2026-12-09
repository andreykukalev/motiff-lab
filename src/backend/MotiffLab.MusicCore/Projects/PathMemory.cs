using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// A door of the path at a place the player worked (v1.16 plan item 4, decision record 0040): «Послушать» (the place sounded
/// whole), «Сам» (v1.18, project file 23: the notes closed, then opened to check), «Как сыграть», «Понять», «Своё» and
/// «Дальше», in the order the shelf offers them. Only the fact that a door was passed, never how well (the plan's lead
/// decision 2). The file names them in lower camel case ("howToPlay", "tryFirst").
/// </summary>
public enum PathDoor
{
    Listen,
    TryFirst,
    HowToPlay,
    Understand,
    Own,
    Next,
}

/// <summary>
/// A place the player worked at (project file 22, "workspace.path"; decision record 0040): a span of the working notes,
/// whatever its length (the same span is the same place), the doors passed there in <see cref="PathDoor"/>'s order, the one
/// passed last and when. Its name is never kept: music-core names it by its role in the form each time it is shown.
/// </summary>
/// <param name="Span">The place, in the working notes' ticks.</param>
/// <param name="Doors">The doors passed, each once, in <see cref="PathDoor"/>'s order; never empty.</param>
/// <param name="Last">The door passed last; one of <paramref name="Doors"/>.</param>
/// <param name="At">When <paramref name="Last"/> was passed, as the app gave it.</param>
public sealed record PathPlace(TickSpan Span, IReadOnlyList<PathDoor> Doors, PathDoor Last, DateTimeOffset At)
{
    /// <summary>
    /// The next door: the first in <see cref="PathDoor"/>'s order not passed here; null when every one was. «Сам» is advised
    /// only on a piece where it was passed somewhere (<paramref name="tried"/>, <see cref="PathMemory.Tried"/>; the 1.18 plan's
    /// default 2): before that the advice starts, as in 1.16, with «Как сыграть». «Сам» passed here passes «Послушать» too:
    /// trying it on one's own began by listening, so the next is «Как сыграть», as the shelf fills it (the 1.18 plan's item 7).
    /// </summary>
    public PathDoor? Next(bool tried) =>
        Enum.GetValues<PathDoor>().Cast<PathDoor?>().FirstOrDefault(door => !Passed(door!.Value) && (tried || door != PathDoor.TryFirst));

    private bool Passed(PathDoor door) => Doors.Contains(door) || (door == PathDoor.Listen && Doors.Contains(PathDoor.TryFirst));

    public bool Equals(PathPlace? other) =>
        other is not null && Span == other.Span && Doors.SequenceEqual(other.Doors) && Last == other.Last && At == other.At;

    public override int GetHashCode() => HashCode.Combine(Span, Doors.Count, Last, At);
}

/// <summary>
/// The rules of the path memory (decision record 0040), pure: the times are passed in. A step at a span joins the place of
/// that span or starts one; at most <see cref="MaxPlaces"/> places are kept, the oldest by <see cref="PathPlace.At"/>
/// dropped; two places on one span (after the work followed new working notes by bars, or two devices merged) are one, their
/// doors united and the later <see cref="PathPlace.At"/> saying the last door.
/// </summary>
public static class PathMemory
{
    /// <summary>The most places kept for a piece; a step past it drops the oldest (the plan's lead decision 1).</summary>
    public const int MaxPlaces = 200;

    /// <summary>
    /// <paramref name="places"/> with <paramref name="door"/> passed at <paramref name="span"/> at <paramref name="at"/>: the
    /// place of that span takes it as its last door, or a new place starts with it; then the oldest of the others beyond
    /// <see cref="MaxPlaces"/> go, never the place just worked.
    /// </summary>
    public static IReadOnlyList<PathPlace> Step(IReadOnlyList<PathPlace> places, TickSpan span, PathDoor door, DateTimeOffset at)
    {
        ArgumentNullException.ThrowIfNull(places);
        PathPlace step = new(span, [door], door, at);
        PathPlace? kept = places.FirstOrDefault(place => place.Span == span);
        // The step is the latest, whatever the time it was given: it says the last door.
        PathPlace placed = kept is null ? step : step with { Doors = Doors(kept.Doors.Append(door)) };
        List<PathPlace> others = [.. places.Where(place => place.Span != span)];
        return Ordered((others.Count < MaxPlaces ? others : others.OrderByDescending(static place => place.At).Take(MaxPlaces - 1)).Append(placed));
    }

    /// <summary>
    /// <paramref name="project"/> with <paramref name="door"/> passed at <paramref name="span"/> at <paramref name="at"/>
    /// (<see cref="Step"/>); an extension, so <see cref="Project"/> holds only the places.
    /// </summary>
    public static Project WithPathStep(this Project project, TickSpan span, PathDoor door, DateTimeOffset at)
    {
        ArgumentNullException.ThrowIfNull(project);
        return project with { PathPlaces = Step(project.PathPlaces, span, door, at) };
    }

    /// <summary>Whether «Сам» was passed at any of <paramref name="places"/>: then it is advised where it was not (<see cref="PathPlace.Next"/>).</summary>
    public static bool Tried(IReadOnlyList<PathPlace> places)
    {
        ArgumentNullException.ThrowIfNull(places);
        return places.Any(static place => place.Doors.Contains(PathDoor.TryFirst));
    }

    /// <summary>The place with the latest <see cref="PathPlace.At"/>, the later span on a tie; null for none.</summary>
    public static PathPlace? Latest(IReadOnlyList<PathPlace> places) =>
        places.OrderBy(static place => place.At).ThenBy(static place => place.Span.Onset).ThenBy(static place => place.Span.Duration).LastOrDefault();

    /// <summary>
    /// The places one to a span, in time order (by onset, then length): two on one span united
    /// (<see cref="United"/>), as the work followed by bars or a file may bring them.
    /// </summary>
    public static IReadOnlyList<PathPlace> Ordered(IEnumerable<PathPlace> places) =>
        [.. places.GroupBy(static place => place.Span).Select(static same => same.Aggregate(United))
            .OrderBy(static place => place.Span.Onset).ThenBy(static place => place.Span.Duration)];

    /// <summary>
    /// Two records of one place as one (the plan's lead decision 1): the doors of both, and the last door and time of the
    /// later; on the same time, <paramref name="one"/>'s.
    /// </summary>
    public static PathPlace United(PathPlace one, PathPlace other)
    {
        ArgumentNullException.ThrowIfNull(one);
        ArgumentNullException.ThrowIfNull(other);
        PathPlace later = other.At > one.At ? other : one;
        return later with { Doors = Doors(one.Doors.Concat(other.Doors)) };
    }

    /// <summary>
    /// Two copies' places merged against <paramref name="before"/>, the places both last agreed on (null: none kept, a union,
    /// 0026 S4), span by span: a place changed on one side only takes that side; one on a single side comes in, unless it
    /// was in the base as it is and the other side dropped it (by <see cref="MaxPlaces"/>, or moved it with its bars);
    /// changed on both, the two are united, never a conflict.
    /// </summary>
    public static IReadOnlyList<PathPlace> Merged(IReadOnlyList<PathPlace> mine, IReadOnlyList<PathPlace> theirs, IReadOnlyList<PathPlace>? before)
    {
        ArgumentNullException.ThrowIfNull(mine);
        ArgumentNullException.ThrowIfNull(theirs);
        Dictionary<TickSpan, PathPlace> ours = mine.ToDictionary(static place => place.Span);
        Dictionary<TickSpan, PathPlace> other = theirs.ToDictionary(static place => place.Span);
        Dictionary<TickSpan, PathPlace> was = (before ?? []).ToDictionary(static place => place.Span);
        List<PathPlace> merged = [];
        foreach (TickSpan span in ours.Keys.Union(other.Keys))
        {
            PathPlace? one = ours.GetValueOrDefault(span);
            PathPlace? two = other.GetValueOrDefault(span);
            PathPlace? old = was.GetValueOrDefault(span);
            PathPlace? kept = (one, two) switch
            {
                ({ } a, { } b) => a.Equals(b) || b.Equals(old) ? a : a.Equals(old) ? b : United(a, b),
                ({ } a, null) => a.Equals(old) ? null : a,
                (null, { } b) => b.Equals(old) ? null : b,
                _ => null,
            };
            if (kept is not null)
            {
                merged.Add(kept);
            }
        }

        return Ordered(merged);
    }

    /// <summary>The doors each once, in <see cref="PathDoor"/>'s order.</summary>
    private static PathDoor[] Doors(IEnumerable<PathDoor> doors) => [.. doors.Distinct().Order()];
}