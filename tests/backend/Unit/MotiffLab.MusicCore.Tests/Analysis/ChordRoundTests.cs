using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Analysis.ChordProgressionsTests;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// «Аккорды по кругу» (brief 4.4.15, <see cref="ChordRound"/>): the chords of a place in the bars where the piece has
/// them, one block chord where the harmony changes, a bar with no chord and a chord too unsure to name both silent.
/// </summary>
public class ChordRoundTests
{
    private const long Bar = 1920;

    private static readonly MeterMap s_meter = new([new MeterChange(Tick.Zero, new TimeSignature(4, 4))], 0);

    private static TickSpan Bars(int first, int last) => TickSpan.FromBounds(new Tick((first - 1) * Bar), new Tick(last * Bar));

    private static IReadOnlyList<ChordRoundBar> Round(TickSpan place, params string[] bars) => ChordRound.Of(Map([], bars), s_meter, place, Words.Russian);

    [Fact]
    public void Each_bar_of_the_place_has_its_chord_in_the_bar_where_the_piece_has_it()
    {
        IReadOnlyList<ChordRoundBar> round = Round(Bars(2, 5), "C", "-", "Am", "E", "Am?", "F");

        Assert.Equal([2, 3, 4, 5], round.Select(static bar => bar.Bar));
        Assert.Equal(
            [ChordRoundState.Silent, ChordRoundState.Sounds, ChordRoundState.Sounds, ChordRoundState.Unnamed],
            round.Select(static bar => bar.State));
        Assert.Equal(["", "Am", "E", ""], round.Select(static bar => bar.Symbol));
        Assert.Equal(["", "ля минор", "ми мажор", ""], round.Select(static bar => bar.Name));
        Assert.Equal(Bars(3, 3), round[1].Span);
        Assert.Equal([9, 0, 4], round[1].Pitches.Select(static pitch => pitch % 12).Order().OrderBy(static tone => (tone + 3) % 12));
        Assert.Empty(round[0].Pitches);
        Assert.Empty(round[3].Pitches);
        Assert.Equal("A minor", ChordRound.Of(Map([], "Am"), s_meter, Bars(1, 1), Words.English)[0].Name);
    }

    [Fact]
    public void A_chord_sounds_once_where_the_harmony_changes_and_holds_until_the_next_change()
    {
        IReadOnlyList<Note> notes = ChordRound.Strokes(Round(Bars(1, 6), "Am", "Am", "E", "-", "E", "Am?"));

        (long Onset, long End)[] strokes = [.. notes.Select(static note => (note.Span.Onset.Value, note.Span.End.Value)).Distinct()];
        Assert.Equal([(0, 2 * Bar), (2 * Bar, 3 * Bar), (4 * Bar, 5 * Bar)], strokes);
        Assert.Equal(9, notes.Count);
        Assert.All(notes, static note =>
        {
            Assert.Equal(Provenance.Inferred, note.Attribution.Provenance);
            Assert.Equal(ChordRound.Velocity, note.Velocity);
            Assert.Null(note.Hand);
        });
        Assert.Equal(notes.Count, notes.Select(static note => note.Id).Distinct().Count());
    }

    [Fact]
    public void A_place_that_starts_inside_a_held_chord_strikes_it_at_its_own_start()
    {
        // Looped from bar 2, the chord struck in bar 1 would never sound: the round is the place's own.
        IReadOnlyList<Note> notes = ChordRound.Strokes(Round(Bars(2, 3), "Am", "Am", "Am", "E"));

        Assert.Equal([(Bar, 3 * Bar)], notes.Select(static note => (note.Span.Onset.Value, note.Span.End.Value)).Distinct());
    }

    [Fact]
    public void A_place_cut_inside_a_bar_sounds_only_its_part_of_the_bar()
    {
        var place = TickSpan.FromBounds(new Tick(Bar / 2), new Tick(Bar + Bar / 4));

        IReadOnlyList<ChordRoundBar> round = Round(place, "Am", "E");

        Assert.Equal([TickSpan.FromBounds(new Tick(Bar / 2), new Tick(Bar)), TickSpan.FromBounds(new Tick(Bar), new Tick(Bar + Bar / 4))], round.Select(static bar => bar.Span));
    }

    [Fact]
    public void A_place_with_no_named_chord_sounds_nothing()
    {
        IReadOnlyList<ChordRoundBar> round = Round(Bars(1, 3), "-", "Am?", "-");

        Assert.DoesNotContain(round, static bar => bar.State == ChordRoundState.Sounds);
        Assert.Empty(ChordRound.Strokes(round));
    }
}