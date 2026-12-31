using System.Globalization;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>The bass of a left hand's broken chords (<see cref="BrokenBass"/>) on bars of real pieces, each in semitones from its first note, even over the bar.</summary>
public class BrokenBassTests
{
    private const int First = 48;

    private static string? Read(int beats, int unit, string bar, int lastTicks = 0)
    {
        int[] steps = [.. bar.Split([' ', '|'], StringSplitOptions.RemoveEmptyEntries).Select(static step => int.Parse(step, CultureInfo.InvariantCulture))];
        Bar at = new MeterMap([new MeterChange(Tick.Zero, new TimeSignature(beats, unit))]).BarAt(Tick.Zero);
        long each = (at.Span.Duration - lastTicks) / (lastTicks > 0 ? steps.Length - 1 : steps.Length);
        Note[] line = [.. steps.Select((step, index) => new Note
        {
            Id = $"n{index}",
            Pitch = new Pitch(First + step),
            Span = new TickSpan(new Tick(index * each), index == steps.Length - 1 && lastTicks > 0 ? lastTicks : each),
            Velocity = 80,
            Track = 0,
            Attribution = Attribution.Imported,
        })];
        return BrokenBass.Figures(line, at) is { } figures ? string.Join(" | ", figures.Select(static figure => string.Join(" ", figure.Select(static note => note.Pitch.MidiNumber - First)))) : null;
    }

    [Theory]
    [InlineData("Mozart, K. 545, first movement, bar 1", 4, 4, "0 7 4 7 0 7 4 7")]
    [InlineData("the same, bar 2: in inversion, over its bass and not its root", 4, 4, "0 5 3 5 0 5 3 5")]
    [InlineData("Mozart, K. 332, first movement, bar 1", 3, 4, "0 4 7 4 7 4")]
    [InlineData("the same, bar 3: a fourth and a sixth over the bass held on", 3, 4, "0 5 9 5 9 5")]
    [InlineData("the same, bar 86", 3, 4, "0 4 7 12 0 4 7 12 0 4 7 12")]
    [InlineData("the same, bar 87: the last beat another chord over the same bass", 3, 4, "0 4 7 12 0 4 7 12 | 0 5 7 12")]
    [InlineData("Mozart, K. 331, finale, bar 119", 2, 4, "0 7 4 7 0 7 4 7")]
    [InlineData("Haydn, Hob. XVI:49, first movement, bar 29", 3, 4, "0 7 4 7 0 7 4 7 0 7 4 7")]
    [InlineData("Haydn, Hob. XVI:48, bar 121, in triplets", 3, 4, "0 4 7 0 4 7 0 4 7 0 4 7 0 4 7 0 4 7")]
    [InlineData("Beethoven, Für Elise, bar 3", 3, 8, "0 12 16")]
    [InlineData("Beethoven, op. 14 no. 1, finale, bar 3: four basses going down", 2, 2, "0 4 9 | -1 2 7 | -3 0 6 | -5 -1 4")]
    [InlineData("the same, bar 4: a bass a step up and back", 2, 2, "0 3 8 | 1 5 8 | 0 3 8 | -2 1 8")]
    [InlineData("Beethoven, op. 53, finale, bar 31", 2, 4, "0 7 12 16 19 12 16 19")]
    [InlineData("the same, bar 42: a chord over its fifth", 2, 4, "0 5 12 5 0 9 12 9")]
    [InlineData("Beethoven, op. 13, first movement, bar 94", 2, 2, "0 12 4 12 | -1 11 4 11")]
    [InlineData("Schubert, D. 894, second movement, bar 42", 3, 8, "0 4 9 4 0 4 9 4 0 4 9 4")]
    [InlineData("the same, bar 46: the last eighth on a bass of its own", 3, 8, "0 3 8 3 0 3 8 3 | 1 5 8 5")]
    [InlineData("Chopin, op. 23, bar 167", 6, 4, "0 7 12 16 12 7 0 7 12 19 12 7")]
    [InlineData("Chopin, op. 35, third movement, bar 31", 4, 4, "0 7 16 24 0 7 16 24")]
    [InlineData("a bar from the tonic to the dominant", 4, 4, "0 4 7 4 | -5 -1 2 -1")]
    [InlineData("and up to the dominant", 4, 4, "0 4 7 4 | 7 11 14 11")]
    [InlineData("A minor and C, a beat each: two chords and not one of seven", 2, 4, "0 3 7 3 | 3 7 10 7")]
    [InlineData("a seventh chord over its root", 4, 4, "0 4 7 10 0 4 7 10")]
    public void A_clear_broken_chord_stands_on_the_note_it_starts_from(string piece, int beats, int unit, string bar)
    {
        Assert.NotEmpty(piece);
        Assert.Equal(bar, Read(beats, unit, bar));
    }

    [Theory]
    [InlineData("Beethoven, op. 13, first movement, bar 11: an octave broken", 2, 2, "0 12 0 12 0 12 0 12")]
    [InlineData("the same, bar 15: its bass goes up a step", 2, 2, "0 12 0 12 2 14 2 14")]
    [InlineData("Beethoven, op. 31 no. 3, second movement, bar 14: one note again and again", 2, 4, "0 0 0 0")]
    [InlineData("Haydn, Hob. XVI:49, bar 30: a bass moving under a held note", 3, 4, "0 5 3 5 0 5 -2 5 -3 5 0 5")]
    [InlineData("Mozart, K. 332, first movement, bar 173: the end goes back inside the chord", 3, 4, "0 4 7 12 5 8")]
    [InlineData("Chopin, op. 10 no. 12, bar 10: seconds inside the figure", 4, 4, "0 7 12 14 15 14 12 7 0 7 12 14 15 14 12 7")]
    [InlineData("Chopin, op. 39, bar 160: leaps down", 3, 4, "0 -7 -3 -12 -3 -12")]
    [InlineData("Mozart, K. 332, first movement, bar 69: a turn", 3, 4, "0 -1 0 -1 0 -1")]
    [InlineData("a scale", 4, 4, "0 2 4 5 7 9 11 12")]
    [InlineData("Haydn, Hob. XVI:48, second movement, bar 19: a second over the bass, or a bass moving up", 2, 4, "0 7 2 7")]
    [InlineData("two notes", 2, 4, "0 7")]
    public void Where_a_note_could_as_well_be_a_bass_of_its_own_nothing_is_said(string piece, int beats, int unit, string bar)
    {
        Assert.NotEmpty(piece);
        Assert.Null(Read(beats, unit, bar));
    }

    [Theory]
    [InlineData("0 7 4 7 | -5", true)]
    [InlineData("0 4 7 4 | 0", true)]
    [InlineData("0 4 7 12", false)]
    [InlineData("0 4 7 4 7", false)]
    public void A_long_note_that_ends_the_line_is_a_bass_of_its_own_or_the_bar_is_not_clear(string bar, bool clear) =>
        Assert.Equal(clear ? bar : null, Read(4, 4, bar, lastTicks: 960));
}