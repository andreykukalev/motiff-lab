using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>How the bookmarks go with the musician's own phrases (kit behaviour, «Закладки у нот»; #1440).</summary>
public static class PhraseBookmarks
{
    /// <summary>
    /// The project with the musician's phrases as an edit left them. Where one boundary moved, by the edit or by its Undo
    /// (<see cref="OwnPhrases.MovedTo"/>), a bookmark over a phrase or a part beside it, whole or as a tap selects it
    /// (<see cref="FormAnalyzer.Selectable(TickSpan, int, MeterMap)"/>), moves with that place; every other stays on its bars,
    /// as all do when a phrase goes.
    /// </summary>
    public static Project WithPhrases(Project project, OwnPhrases phrases, MeterMap meter)
    {
        ArgumentNullException.ThrowIfNull(project);
        ArgumentNullException.ThrowIfNull(phrases);
        ArgumentNullException.ThrowIfNull(meter);
        TickSpan Selected(TickSpan span) => FormAnalyzer.Selectable(span, meter.BarAt(span.Onset).Number, meter);
        Dictionary<TickSpan, TickSpan> moved = [];
        foreach ((TickSpan was, TickSpan now) in project.Phrases.MovedTo(phrases))
        {
            moved.TryAdd(Selected(was), Selected(now));
            moved[was] = now;
        }

        Bookmark Placed(Bookmark bookmark) => moved.TryGetValue(bookmark.Span, out TickSpan now) ? bookmark.At(now, meter, meter) : bookmark;
        return project with
        {
            Phrases = phrases,
            Bookmarks = moved.Count == 0 ? project.Bookmarks : [.. project.Bookmarks.Select(Placed)],
        };
    }
}