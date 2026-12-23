using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>«Те же ноты» (kit O-05): the places of a piece where exactly a place's notes sound, at the same spot of the bar.</summary>
public class SameNotesTests
{
    private const int Bar = 4 * 480;

    private static Note[] Notes(params (long At, long Length, int Pitch)[] notes) => [.. notes.Select(static (note, index) => new Note
    {
        Id = $"n{index}",
        Pitch = new Pitch(note.Pitch),
        Span = new TickSpan(new Tick(note.At), note.Length),
        Velocity = 80,
        Track = 0,
        Attribution = Attribution.Imported,
    })];

    private static TickSpan Span(long onset, long end) => TickSpan.FromBounds(new Tick(onset), new Tick(end));

    [Fact]
    public void Another_octave_or_order_is_the_same_and_one_note_more_is_not()
    {
        Note[] notes = Notes(
            (0, Bar, 64), (960, 480, 71),
            (Bar, 480, 71), (Bar + 480, 480, 52),
            (2 * Bar, Bar, 64), (2 * Bar, 480, 71), (2 * Bar, 480, 68),
            (3 * Bar, Bar, 64));

        Assert.Equal([4, 11], SameNotes.Sounding(notes, Span(0, Bar)));
        Assert.Equal([Span(Bar, 2 * Bar)], SameNotes.Elsewhere(notes, MeterMap.Default, Span(0, Bar), new Tick(4 * Bar)));
        // Half a bar is looked for in the same half.
        Assert.Equal([Span(3 * Bar, (3 * Bar) + 960)], SameNotes.Elsewhere(notes, MeterMap.Default, Span(0, 960), new Tick(4 * Bar)));
    }

    [Fact]
    public void Nothing_sounding_a_bar_of_another_length_and_places_over_each_other_are_not_offered()
    {
        Note[] same = [.. Enumerable.Range(0, 6).SelectMany(bar => Notes((bar * Bar, 480, 64), ((bar * Bar) + 480, 480, 71)))];

        Assert.Empty(SameNotes.Elsewhere(same, MeterMap.Default, Span(1440, Bar), new Tick(6 * Bar)));
        Assert.Equal([Span(2 * Bar, 4 * Bar), Span(4 * Bar, 6 * Bar)], SameNotes.Elsewhere(same, MeterMap.Default, Span(0, 2 * Bar), new Tick(6 * Bar)));
        var changing = new MeterMap([new MeterChange(Tick.Zero, TimeSignature.CommonTime), new MeterChange(new Tick(Bar), new TimeSignature(3, 4))]);
        Assert.Empty(SameNotes.Elsewhere(Notes((0, 480, 64), (Bar, 480, 64)), changing, Span(0, Bar), new Tick(Bar + 1440)));
    }
}
