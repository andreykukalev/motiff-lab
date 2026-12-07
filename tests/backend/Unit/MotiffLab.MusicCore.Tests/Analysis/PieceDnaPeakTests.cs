using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// The piece's peak (v1.15, «Где вершина», <see cref="PieceDna.Peak"/>): the bars where at least two of the map's measures
/// (highest note, notes a beat, loudness where the notes have it) reach their top together, and only those it names.
/// </summary>
public class PieceDnaPeakTests
{
    private const long Quarter = 480;
    private const long Sixteenth = 120;
    private const long Bar = 4 * Quarter;

    /// <summary>Twelve bars of 4/4: a quarter C4 a beat, and the <paramref name="busy"/> bars in sixteenths from <paramref name="top"/> up.</summary>
    private static List<Note> Piece(int[] busy, int top, int loud = 80, int calm = 80)
    {
        var notes = new List<Note>();
        for (int bar = 1; bar <= 12; bar++)
        {
            long start = (bar - 1) * Bar;
            bool climax = busy.Contains(bar);
            long step = climax ? Sixteenth : Quarter;
            for (long at = start; at < start + Bar; at += step)
            {
                notes.Add(N(climax ? top + (int)((at - start) / Sixteenth % 4) : 60, at, step, climax ? loud : calm));
            }
        }

        return notes;
    }

    private static Note N(int pitch, long onset, long duration, int velocity) => new()
    {
        Id = $"n{onset}_{pitch}",
        Pitch = new Pitch(pitch),
        Span = new TickSpan(new Tick(onset), duration),
        Velocity = velocity,
        Track = 0,
        Attribution = Attribution.Imported,
    };

    private static PieceDna Map(IReadOnlyList<Note> notes, Words words = default) =>
        PieceDna.Build(notes, MeterMap.Default, [], new Tick(12 * Bar), null, null, words);

    [Fact]
    public void The_peak_is_where_the_highest_notes_and_the_busiest_bars_meet_and_says_only_that()
    {
        DnaPeak peak = Assert.IsType<DnaPeak>(Map(Piece([9, 10], top: 84)).Peak);

        // The four bars around the climax are trimmed to the two that are at the top themselves.
        Assert.Equal((9, 10), (peak.FirstBar, peak.LastBar));
        Assert.Equal([PeakMeasure.Highest, PeakMeasure.Busiest], peak.Why);
        Assert.Equal("The peak: the highest notes and the busiest stretch of the piece meet here, bars 9–10.", peak.Text);
        Assert.Equal("Вершина: здесь сходятся самые высокие ноты и самое плотное движение пьесы, такты 9–10.", Map(Piece([9, 10], top: 84), Words.For("ru")).Peak!.Text);
    }

    [Fact]
    public void Loudness_is_named_only_where_the_notes_are_played_louder_and_softer()
    {
        DnaPeak peak = Assert.IsType<DnaPeak>(Map(Piece([9, 10], top: 84, loud: 110, calm: 60)).Peak);

        Assert.Equal([PeakMeasure.Highest, PeakMeasure.Busiest, PeakMeasure.Loudest], peak.Why);
        Assert.Contains("the loudest playing", peak.Text, StringComparison.Ordinal);
    }

    [Fact]
    public void Measures_that_never_meet_and_a_piece_too_short_to_build_give_no_peak()
    {
        // The busiest bars are low; the highest note is alone, far from them.
        List<Note> apart = Piece([9, 10], top: 48);
        apart[0] = apart[0] with { Pitch = new Pitch(96) };
        Assert.Null(Map(apart).Peak);

        Note[] four = [.. Piece([2], top: 84).Where(note => note.Span.Onset.Value < 4 * Bar)];
        Assert.Null(PieceDna.Build(four, MeterMap.Default, [], new Tick(4 * Bar), null, null).Peak);
    }
}