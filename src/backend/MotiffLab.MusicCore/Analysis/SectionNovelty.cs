using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>What one of the musician's sections brings that the piece has not had before it.</summary>
/// <param name="Bars">Its bars with a note that starts in them.</param>
/// <param name="New">Those of them that repeat no bar before the section (<see cref="HeardBar.Repeats"/>).</param>
/// <param name="Opening">Whether the piece starts with it, a pickup aside, so there is nothing before it to repeat.</param>
/// <param name="Repeats">The earlier section it repeats most of; null for one that is new or repeats only what no section holds.</param>
internal sealed record SectionNews(OwnSection Section, int Bars, int New, bool Opening, OwnSection? Repeats)
{
    /// <summary>A section with no more than this part of its bars new is a repeat with changes.</summary>
    private const int RepeatPart = 4;

    /// <summary>Whether it is new rather than a repeat.</summary>
    public bool IsNew => !Opening && New * RepeatPart > Bars;
}

/// <summary>A bar by all that starts in it in both hands, each note with its place in the bar and its hand.</summary>
/// <param name="Shape">The same by its intervals, for a repeat that is moved; null where all starts at once, which moved is another chord and no repeat.</param>
internal sealed record HeardBar(Bar Bar, string Notes, string? Shape)
{
    /// <summary>Whether it is <paramref name="earlier"/> again, note for note or moved whole. Notes shared out between the hands in another way are played anew, so they are no repeat.</summary>
    public bool Repeats(HeardBar earlier) => Notes == earlier.Notes || (Shape is not null && Shape == earlier.Shape);

    /// <summary>The bars of <paramref name="notes"/> a note starts in, in order.</summary>
    public static IReadOnlyList<HeardBar> Of(IReadOnlyList<Note> notes, MeterMap meter) =>
        [.. notes.GroupBy(note => meter.BarAt(note.Span.Onset).Number).OrderBy(static bar => bar.Key).Select(inBar =>
        {
            Bar bar = meter.GetBar(inBar.Key);
            Note[] ordered = [.. inBar.OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Hand?.Value).ThenBy(static note => note.Pitch.MidiNumber)];
            (string pitches, string shape) = StructureAnalyzer.BarLine(bar, ordered);
            string hands = string.Concat(ordered.Select(static note => $"/{note.Hand?.Value}"));
            return new HeardBar(bar, pitches + hands, ordered[0].Span.Onset < ordered[^1].Span.Onset ? shape + hands : null);
        })];
}

/// <summary>
/// What is new in the piece and what comes again, counted by the musician's sections and called by their names (brief
/// 4.7.8; canvas O-06). Each section is held against what sounds before it, not against itself: a figure it says twice is
/// still new in the piece. A bar belongs to the section it starts in. Pure.
/// </summary>
internal static class SectionNovelty
{
    /// <summary>The sections in time order; empty for fewer than two, which leave nothing to compare.</summary>
    public static IReadOnlyList<SectionNews> Of(IReadOnlyList<Note> notes, MeterMap meter, IReadOnlyList<OwnSection> sections)
    {
        if (sections.Count < 2)
        {
            return [];
        }

        IReadOnlyList<HeardBar> bars = HeardBar.Of(notes, meter);
        HeardBar[][] held = [.. sections.Select(section => bars.Where(bar => section.Span.Contains(bar.Bar.Span.Onset)).ToArray())];
        return [.. sections.Select((section, index) => News(section, held[index], [.. bars.Where(bar => bar.Bar.Span.Onset < section.Span.Onset)], [.. sections.Take(index).Zip(held)]))];
    }

    private static SectionNews News(OwnSection section, HeardBar[] bars, HeardBar[] before, (OwnSection Section, HeardBar[] Bars)[] earlier)
    {
        int fresh = bars.Count(bar => !before.Any(bar.Repeats));
        var news = new SectionNews(section, bars.Length, fresh, Opening: before.All(static bar => bar.Bar.IsPickup), null);
        if (news.Opening || news.IsNew)
        {
            return news;
        }

        // The first of several it repeats as much of: a return is told by where the music was heard first.
        (OwnSection Section, int Shared)[] shared = [.. earlier.Select(other => (other.Section, bars.Count(bar => other.Bars.Any(bar.Repeats)))).Where(static other => other.Item2 > 0)];
        return shared.Length == 0 ? news : news with { Repeats = shared.MaxBy(static other => other.Shared).Section };
    }
}