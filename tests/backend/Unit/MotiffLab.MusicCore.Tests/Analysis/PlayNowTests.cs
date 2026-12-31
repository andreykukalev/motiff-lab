using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Analysis.ChordProgressionsTests;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>«Сыграть сразу» (brief 4.7.9, <see cref="PlayNow"/>): the bass and the chords of a place, taken and held, one a bar.</summary>
public class PlayNowTests
{
    private const long Bar = 1920;

    private static readonly MeterMap s_meter = new([new MeterChange(Tick.Zero, new TimeSignature(4, 4))], 0);

    private static IReadOnlyList<ChordRoundBar> Round(params string[] bars) =>
        ChordRound.Of(Map([], bars), s_meter, TickSpan.FromBounds(Tick.Zero, new Tick(bars.Length * Bar)), Words.English);

    private static (long At, int[] Pitches)[] Struck(IReadOnlyList<Note> notes) =>
        [.. notes.GroupBy(static note => note.Span.Onset.Value).Select(static held => (held.Key, held.Select(static note => note.Pitch.MidiNumber).ToArray()))];

    [Fact]
    public void The_bass_is_struck_in_every_bar_that_has_a_chord_and_in_no_other()
    {
        IReadOnlyList<Note> notes = PlayNow.Notes(Round("-", "Am", "Am", "E", "Am?"), PlayNowBass.One);

        Assert.Equal([(Bar, 45), (2 * Bar, 45), (3 * Bar, 40)], notes.Select(static note => (note.Span.Onset.Value, note.Pitch.MidiNumber)));
        Assert.All(notes, static note =>
        {
            Assert.Equal(Bar, note.Span.Duration);
            Assert.Equal(Provenance.Inferred, note.Attribution.Provenance);
        });
    }

    [Theory]
    [InlineData(PlayNowBass.Octave, "Am", new[] { 45, 57 })]
    [InlineData(PlayNowBass.Fifth, "Am", new[] { 45, 52 })]
    public void An_octave_or_the_chords_own_fifth_lies_over_the_root(PlayNowBass bass, string chord, int[] pitches) =>
        Assert.Equal(pitches, Struck(PlayNow.Notes(Round(chord), bass)).Single().Pitches);

    [Fact]
    public void Under_a_diminished_chord_the_fifth_is_the_chords_own()
    {
        var bar = new ChordRoundBar(1, TickSpan.FromBounds(Tick.Zero, new Tick(Bar)), ChordRoundState.Sounds, "Bdim", "", [59, 62, 65]) { Chord = new ChordLabel(11, ChordQuality.Diminished) };

        Assert.Equal([47, 53], Struck(PlayNow.Notes([bar], PlayNowBass.Fifth)).Single().Pitches);
    }

    [Fact]
    public void The_chords_are_taken_again_in_every_bar()
    {
        IReadOnlyList<ChordRoundBar> bars = Round("Am", "Am", "E");

        Assert.Equal([(0L, bars[0].Pitches), (Bar, bars[1].Pitches), (2 * Bar, bars[2].Pitches)], Struck(PlayNow.Notes(bars, null)).Select(static held => (held.At, (IReadOnlyList<int>)held.Pitches)), Same);
    }

    [Fact]
    public void The_picture_begins_with_the_first_chord_and_the_melody_with_the_place()
    {
        IReadOnlyList<ChordRoundBar> bars = Round("-", "-", "Am", "E", "Am", "E");

        Assert.Equal((3, 5), PlayNow.Pictured(bars));
        Assert.Equal((2, 2), PlayNow.Pictured(Round("-", "Am")));
        Assert.Null(PlayNow.Pictured(Round("-", "Am?")));
        Assert.Equal((0, 3 * Bar), (PlayNow.Beginning(bars).Onset.Value, PlayNow.Beginning(bars).End.Value));
        Assert.Equal(2 * Bar, PlayNow.Beginning(Round("Am", "E")).End.Value);
    }

    private static bool Same((long At, IReadOnlyList<int> Pitches) one, (long At, IReadOnlyList<int> Pitches) other) => one.At == other.At && one.Pitches.SequenceEqual(other.Pitches);
}