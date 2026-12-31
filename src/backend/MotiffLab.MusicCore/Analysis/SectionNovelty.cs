using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>What is new in one of the musician's sections.</summary>
/// <param name="Bars">Its bars with a note that starts in them.</param>
/// <param name="New">Those of them that are new in the piece (<see cref="StructureAnalyzer.NewMaterialBars"/>).</param>
/// <param name="Repeats">The earlier section it repeats most of; null for one with more that is new, or that repeats only what no section holds.</param>
internal sealed record SectionNews(OwnSection Section, int Bars, int New, OwnSection? Repeats);

/// <summary>A bar by its line, the highest note at each onset: what the repeats of the piece are told by.</summary>
/// <param name="Pitches">Its onsets from the bar line with its pitches.</param>
/// <param name="Shape">The same with its intervals, for a repeat at another pitch; null for one note, which moved is any other.</param>
internal sealed record MelodyBar(Bar Bar, string Pitches, string? Shape)
{
    /// <summary>Whether it is <paramref name="earlier"/> again, note for note or all of it moved.</summary>
    public bool Repeats(MelodyBar earlier) => Pitches == earlier.Pitches || (Shape is not null && Shape == earlier.Shape);

    /// <summary>The bars a note of <paramref name="line"/> (<see cref="StructureAnalyzer.Line"/>) starts in, in order.</summary>
    public static IReadOnlyList<MelodyBar> Of(Note[] line, MeterMap meter) =>
        [.. line.GroupBy(note => meter.BarAt(note.Span.Onset).Number).Select(inBar =>
        {
            Bar bar = meter.GetBar(inBar.Key);
            Note[] notes = [.. inBar];
            (string pitches, string shape) = StructureAnalyzer.BarLine(bar, notes);
            return new MelodyBar(bar, pitches, notes.Length > 1 ? shape : null);
        })];
}

/// <summary>
/// The new bars of the piece counted by the musician's sections (brief 4.7.8; canvas O-06): the same count as the whole
/// piece's, so the sections' numbers add up to it. A section with no more than a quarter of its bars new is told by the
/// earlier section it repeats most of. A bar belongs to the section it starts in. Pure.
/// </summary>
internal static class SectionNovelty
{
    /// <summary>A section with no more than this part of its bars new is a repeat.</summary>
    private const int RepeatPart = 4;

    /// <summary>The sections in time order.</summary>
    /// <param name="newBars">The new bars of the piece, by number.</param>
    public static IReadOnlyList<SectionNews> Of(IReadOnlyList<Note> notes, MeterMap meter, IReadOnlyList<int> newBars, IReadOnlyList<OwnSection> sections)
    {
        IReadOnlyList<MelodyBar> bars = MelodyBar.Of(StructureAnalyzer.Line(notes), meter);
        MelodyBar[][] held = [.. sections.Select(section => bars.Where(bar => section.Span.Contains(bar.Bar.Span.Onset)).ToArray())];
        return [.. sections.Select((section, index) =>
        {
            int fresh = held[index].Count(bar => newBars.Contains(bar.Bar.Number));
            return new SectionNews(section, held[index].Length, fresh, fresh * RepeatPart > held[index].Length ? null : Earlier(held[index], [.. sections.Take(index).Zip(held)]));
        })];
    }

    /// <summary>The first of the earlier sections that share the most bars with these; null where none shares any. A return is told by where the music was heard first.</summary>
    private static OwnSection? Earlier(MelodyBar[] bars, (OwnSection Section, MelodyBar[] Bars)[] earlier) => earlier
        .Select(other => (other.Section, Shared: bars.Count(bar => other.Bars.Any(bar.Repeats))))
        .Where(static other => other.Shared > 0)
        .OrderByDescending(static other => other.Shared)
        .Select(static other => other.Section)
        .FirstOrDefault();
}