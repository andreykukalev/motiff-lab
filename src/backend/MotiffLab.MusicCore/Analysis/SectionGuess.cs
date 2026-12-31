using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>A section of the app's own version of the form (canvas VP-10).</summary>
/// <param name="Letter">"A" for the piece's beginning and each return of it; "B", "C"… for what is heard once.</param>
/// <param name="Start">The bar it starts with: a return that begins with the beginning's pickup starts <paramref name="Pickup"/> notes before it.</param>
/// <param name="Pickup">How many notes of the melody before the bar are its own; 0 where it starts with the bar.</param>
/// <param name="Bass">The bass note its first bars repeat and the bar before them does not; null where there is none.</param>
internal sealed record GuessedSection(string Letter, TickSpan Span, Bar Start, int Pickup, Pitch? Bass)
{
    /// <summary>Whether it is the piece's beginning, first or again.</summary>
    public bool IsOpening => Letter == SectionGuess.OpeningLetter;
}

/// <summary>
/// The app's version of the piece's sections, only where the notes ground one (brief 4.7.1; canvas VP-10, VP-17): the
/// beginning comes back at its own pitch, and beside its returns there is music heard nowhere else. An inference, given only
/// when asked for and never set for the musician.
/// </summary>
/// <remarks>
/// It reads the melody line (<see cref="StructureAnalyzer.Line"/>). The beginning is the line of the first
/// <see cref="OpeningBars"/> bars, a pickup aside; it comes back where every note of it is heard again from a bar line at its
/// pitch and in its rhythm, and with the pickup where that is heard again too. The piece falls into stretches from each
/// return to the next. The end of a stretch is a section of its own from the first bar heard in no other stretch on, where it
/// lasts <see cref="LeastBars"/> bars or more and at most one in <see cref="HeardPart"/> of them is heard in another; the rest
/// goes on with the beginning's section. Pure.
/// </remarks>
internal static class SectionGuess
{
    public const string OpeningLetter = "A";

    private const int OpeningBars = 4;

    /// <summary>The fewest bars of a section between two returns: fewer are a part of the beginning's section.</summary>
    private const int LeastBars = 8;

    private const int HeardPart = 4;

    /// <summary>How many bars a repeated bass note holds for to be told.</summary>
    private const int BassBars = 4;

    /// <summary>The sections in time order, the whole piece between them; empty where the notes ground none.</summary>
    public static IReadOnlyList<GuessedSection> Of(IReadOnlyList<Note> notes, MeterMap meter, Tick end)
    {
        Note[] line = StructureAnalyzer.Line(notes);
        if (line.Length == 0)
        {
            return [];
        }

        Bar first = meter.GetBar(Math.Max(meter.BarAt(line[0].Span.Onset).Number, 1));
        Note[] pickup = [.. line.TakeWhile(note => note.Span.Onset < first.Span.Onset)];
        Note[] opening = [.. line.Skip(pickup.Length).TakeWhile(note => note.Span.Onset < meter.GetBar(first.Number + OpeningBars - 1).Span.End)];
        if (opening.Length < StructureAnalyzer.MinNotesForChanged)
        {
            return [];
        }

        long upbeat = opening[0].Span.Onset.Value - first.Span.Onset.Value;
        Bar[] starts = [first, .. StructureAnalyzer.FindRecurrences(line, opening, meter)
            .Where(found => found.IsExact && found.Span.Onset.Value - meter.GetBar(found.FirstBar).Span.Onset.Value == upbeat)
            .Select(found => meter.GetBar(found.FirstBar))];
        IReadOnlyList<MelodyBar>[] stretches = [.. Stretches(MelodyBar.Of(line, meter), starts)];

        // Each section by the bar it starts with; a return that follows no other music goes on with the section before it.
        List<(string Letter, Bar Start)> found = [];
        for (int index = 0; index < stretches.Length; index++)
        {
            if (found.Count == 0 || found[^1].Letter != OpeningLetter)
            {
                found.Add((OpeningLetter, starts[index]));
            }

            if (OfItsOwn(stretches[index], [.. stretches.Where((_, other) => other != index).SelectMany(static other => other)]) is { } own)
            {
                found.Add((LetterOf(found.Count(static section => section.Letter != OpeningLetter)), own));
            }
        }

        return found.Count(static section => section.Letter == OpeningLetter) < 2 ? [] : Sections(found, notes, line, pickup, meter, end);
    }

    private static IEnumerable<IReadOnlyList<MelodyBar>> Stretches(IReadOnlyList<MelodyBar> bars, Bar[] starts) =>
        starts.Select((start, index) => (IReadOnlyList<MelodyBar>)[.. bars.Where(bar => bar.Bar.Number >= start.Number && (index + 1 == starts.Length || bar.Bar.Number < starts[index + 1].Number))]);

    /// <summary>The first bar of what the stretch ends with and no other stretch has; null where it has nothing long enough of its own.</summary>
    private static Bar? OfItsOwn(IReadOnlyList<MelodyBar> stretch, IReadOnlyList<MelodyBar> others)
    {
        HashSet<string> elsewhere = [.. others.Select(static bar => bar.Pitches)];
        for (int index = 0; index <= stretch.Count - LeastBars; index++)
        {
            int left = stretch.Count - index;
            if (!elsewhere.Contains(stretch[index].Pitches) && stretch.Skip(index).Count(bar => elsewhere.Contains(bar.Pitches)) * HeardPart <= left)
            {
                return stretch[index].Bar;
            }
        }

        return null;
    }

    private static string LetterOf(int index) => index < 25 ? $"{(char)('B' + index)}" : $"{index + 2}";

    private static GuessedSection[] Sections(List<(string Letter, Bar Start)> found, IReadOnlyList<Note> notes, Note[] line, Note[] pickup, MeterMap meter, Tick end)
    {
        (Tick From, int Pickup)[] from = [.. found.Select((section, index) =>
            index == 0 ? (Tick.Zero, pickup.Length)
            : section.Letter == OpeningLetter && Before(line, pickup, found[0].Start, section.Start) is { } onset ? (onset, pickup.Length)
            : (section.Start.Span.Onset, 0))];
        return [.. found.Select((section, index) => new GuessedSection(
            section.Letter,
            TickSpan.FromBounds(from[index].From, index + 1 < from.Length ? from[index + 1].From : end),
            section.Start,
            from[index].Pickup,
            section.Letter == OpeningLetter ? null : RepeatedBass(notes, meter, section.Start)))];
    }

    /// <summary>Where the piece's pickup is heard again right before <paramref name="start"/>, note for note; null where it is not, or there is none.</summary>
    private static Tick? Before(Note[] line, Note[] pickup, Bar first, Bar start)
    {
        long offset = start.Span.Onset.Value - first.Span.Onset.Value;
        Note[] before = [.. line.Where(note => note.Span.Onset < start.Span.Onset).TakeLast(pickup.Length)];
        return pickup.Length > 0 && before.Zip(pickup, (note, first) => note.Pitch == first.Pitch && note.Span.Onset.Value - first.Span.Onset.Value == offset).All(static same => same)
            ? before[0].Span.Onset
            : null;
    }

    /// <summary>The lowest note of the bar <paramref name="start"/> and the bars after it, struck more than once in each, where the bar before does not strike it so; else null.</summary>
    private static Pitch? RepeatedBass(IReadOnlyList<Note> notes, MeterMap meter, Bar start)
    {
        Pitch? bass = Repeated(start.Number);
        return bass is not null && Enumerable.Range(start.Number + 1, BassBars - 1).All(bar => Repeated(bar) == bass) && Repeated(start.Number - 1) != bass ? bass : null;

        Pitch? Repeated(int number)
        {
            Note[] inBar = [.. notes.Where(note => meter.GetBar(number).Span.Contains(note.Span.Onset))];
            return inBar.Length > 0 && inBar.Min(static note => note.Pitch) is var lowest && inBar.Count(note => note.Pitch == lowest) > 1 ? lowest : null;
        }
    }
}