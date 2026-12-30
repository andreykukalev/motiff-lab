using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>How the bookmarks go with the musician's own phrases (kit behaviour, «Закладки у нот»; #1440).</summary>
public static class PhraseBookmarks
{
    /// <summary>Where every bookmark of <paramref name="project"/> stands, by its id: what a step of the phrases' Undo keeps.</summary>
    public static IReadOnlyDictionary<string, TickSpan> Places(Project project)
    {
        ArgumentNullException.ThrowIfNull(project);
        return project.Bookmarks.ToDictionary(static bookmark => bookmark.Id, static bookmark => bookmark.Span, StringComparer.Ordinal);
    }

    /// <summary>
    /// The project with the musician's phrases as an edit left them. Where one boundary moved
    /// (<see cref="OwnPhrases.MovedTo"/>), a bookmark over a phrase or a part beside it, whole or as a tap selects it
    /// (<see cref="FormAnalyzer.Selectable(TickSpan, int, MeterMap)"/>), moves with that place, to what a tap selects there; every
    /// other stays on its bars, as all do when a phrase goes. Undo and Redo of a <paramref name="step"/> put the bookmarks it found
    /// back exactly where it says, moved or not; only one put in since goes with its phrase.
    /// </summary>
    public static Project WithPhrases(Project project, OwnPhrases phrases, MeterMap meter, PhraseStepBookmarks? step = null)
    {
        ArgumentNullException.ThrowIfNull(project);
        ArgumentNullException.ThrowIfNull(phrases);
        ArgumentNullException.ThrowIfNull(meter);
        IReadOnlyDictionary<TickSpan, TickSpan> moved = Moved(project.Phrases, phrases, meter);
        TickSpan Place(Bookmark bookmark) =>
            step?.PutBack(bookmark) ?? (moved.TryGetValue(bookmark.Span, out TickSpan now) ? now : bookmark.Span);
        Bookmark Placed(Bookmark bookmark) => Place(bookmark) is var place && place == bookmark.Span ? bookmark : bookmark.At(place, meter, meter);
        return project with
        {
            Phrases = phrases,
            Bookmarks = moved.Count == 0 && step is null ? project.Bookmarks : [.. project.Bookmarks.Select(Placed)],
        };
    }

    /// <summary>Where the places of the phrases and parts beside a boundary moved went. What a tap selects comes first: it is what the musician bookmarks.</summary>
    private static Dictionary<TickSpan, TickSpan> Moved(OwnPhrases before, OwnPhrases after, MeterMap meter)
    {
        TickSpan Selected(TickSpan span) => FormAnalyzer.Selectable(span, meter.BarAt(span.Onset).Number, meter);
        (TickSpan Was, TickSpan Now)[] places = [.. before.MovedTo(after)];
        Dictionary<TickSpan, TickSpan> moved = [];
        foreach ((TickSpan was, TickSpan now) in places.Select(place => (Selected(place.Was), Selected(place.Now))).Concat(places))
        {
            moved.TryAdd(was, now);
        }

        return moved;
    }
}

/// <summary>Where a step of the phrases found the bookmarks (<paramref name="Back"/>) and where it left them (<paramref name="Left"/>), by their ids; for Redo the other way round.</summary>
public sealed record PhraseStepBookmarks(IReadOnlyDictionary<string, TickSpan> Back, IReadOnlyDictionary<string, TickSpan> Left)
{
    /// <summary>Where the step found <paramref name="bookmark"/>; null for one it did not know, or that is not where the step left it.</summary>
    public TickSpan? PutBack(Bookmark bookmark)
    {
        ArgumentNullException.ThrowIfNull(bookmark);
        return Left.TryGetValue(bookmark.Id, out TickSpan left) && left == bookmark.Span && Back.TryGetValue(bookmark.Id, out TickSpan back) ? back : null;
    }
}