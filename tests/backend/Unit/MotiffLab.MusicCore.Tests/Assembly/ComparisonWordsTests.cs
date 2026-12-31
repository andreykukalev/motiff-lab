using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Assembly;

/// <summary>What stands between two compared places and over them (<see cref="ComparisonWords"/>; canvas F-19, F-21, F-24): as short as it can be, never why.</summary>
public class ComparisonWordsTests
{
    private const long Quarter = 480;
    private const long Bar = 4 * Quarter;

    private static Note N(int pitch, long onset, long duration = Quarter, Hand hand = Hand.Right) =>
        ImportedNote.Of($"n{pitch}_{onset}", pitch, onset, duration) with { Hand = new Attributed<Hand>(hand, Attribution.Imported) };

    /// <summary>The words of a comparison of bars 1 and 2, which begin with the same three quarters and end with <paramref name="first"/> and <paramref name="second"/> (from the last quarter, an octave below middle C for the left hand).</summary>
    private static (string Line, string[] Between) Said(Note[] first, Note[] second, bool spoken = false)
    {
        long[] start = [0, Quarter, 2 * Quarter];
        Note[] notes = [.. start.Select(static at => N(67, at)), .. start.Select(static at => N(67, Bar + at)), .. first.Concat(second.Select(static note => note with { Id = note.Id + "b", Span = new TickSpan(note.Span.Onset.Offset(Bar), note.Span.Duration) }))];
        return Said(notes, new TickSpan(Tick.Zero, Bar), new TickSpan(new Tick(Bar), Bar), spoken);
    }

    private static (string Line, string[] Between) Said(Note[] notes, TickSpan first, TickSpan second, bool spoken = false, Words? words = null)
    {
        PlaceComparison compared = PlaceComparison.Of(notes, MeterMap.Default, first, second);
        Words named = words ?? Words.Russian;
        var said = new ComparisonWords(compared, named, (note, one) => PitchSpeller.Spell(note.Pitch.MidiNumber, 0)) { Together = notes.ToLookup(static note => note.Span.Onset) };
        BarText text = spoken ? BarText.Spoken(named) : BarText.OnScreen(named, MeterMap.Default);
        return (said.Line(text, phrases: true), [.. compared.Differences.SelectMany(difference => said.Between(difference, text))]);
    }

    private const long Last = 3 * Quarter;

    [Fact]
    public void One_note_that_became_another() => Assert.Equal(["E → D"], Said([N(64, Last)], [N(62, Last)]).Between);

    [Fact]
    public void A_note_only_as_long_as_another() => Assert.Equal(["восьмая → четверть"], Said([N(64, Last, Quarter / 2)], [N(64, Last)]).Between);

    [Fact]
    public void A_held_note_that_became_several() =>
        Assert.Equal(["A держится → A, B"], Said([N(69, Last)], [N(69, Last, Quarter / 2), N(71, Last + (Quarter / 2), Quarter / 2)]).Between);

    [Fact]
    public void A_note_in_another_octave() => Assert.Equal(["E → E октавой выше"], Said([N(64, Last)], [N(76, Last)]).Between);

    [Fact]
    public void Each_hand_has_a_line_and_the_left_is_named()
    {
        Assert.Equal(["E → D", "левая: A октавой"], Said([N(64, Last), N(45, Last, hand: Hand.Left)], [N(62, Last), N(45, Last, hand: Hand.Left), N(33, Last, hand: Hand.Left)]).Between);
        Assert.Equal(["левая: A октавой, во второй A"], Said([N(45, Last, hand: Hand.Left), N(33, Last, hand: Hand.Left)], [N(45, Last, hand: Hand.Left)], spoken: true).Between);
    }

    [Fact]
    public void A_note_only_one_place_has() => Assert.Equal(["E есть только во второй"], Said([], [N(64, Last)]).Between);

    [Fact]
    public void Two_notes_changed_apart_have_a_line_each_and_the_naming_is_the_musicians()
    {
        Note[] first = [N(64, Last, Quarter / 2), N(68, Last + (Quarter / 2), Quarter / 2)], second = [N(62, Last, Quarter / 2), N(72, Last + (Quarter / 2), Quarter / 2)];

        Assert.Equal(["E → D", "G♯ → C"], Said(first, second).Between);
        Assert.Equal(["ми → ре"], Said([N(64, 0), N(62, Bar), N(67, Quarter), N(67, Bar + Quarter)], new TickSpan(Tick.Zero, Bar), new TickSpan(new Tick(Bar), Bar), words: Words.For("ru", "syllables")).Between);
    }

    [Fact]
    public void A_place_in_another_key_is_said_to_be_the_same_higher_or_lower()
    {
        int[] tune = [60, 62, 64, 65];
        Note[] notes = [.. tune.Select(static (pitch, index) => N(pitch, index * Quarter)), .. tune.Select(static (pitch, index) => N(pitch + 5, Bar + (index * Quarter))), .. tune.Select(static (pitch, index) => N(index == 3 ? 52 : pitch - 12, (2 * Bar) + (index * Quarter)))];
        static TickSpan BarOf(int bar) => new(new Tick((bar - 1) * Bar), Bar);

        Assert.Equal("То же на кварту выше", Said(notes, BarOf(1), BarOf(2)).Line);
        Assert.Equal("То же на октаву ниже, отличается только конец: 1. и 3.", Said(notes, BarOf(1), BarOf(3)).Line);
        Assert.Equal("The same a fourth higher", Said(notes, BarOf(1), BarOf(2), words: Words.English).Line);
    }

    [Fact]
    public void A_bar_more_and_the_end_are_told_apart()
    {
        // Bars 1–4 and 5–7: bar 2 only in the first, and the last bars differ (canvas F-21).
        int[][] bars = [[60, 62, 64, 65], [67, 67, 67, 67], [69, 69, 71, 71], [72, 72, 72, 72], [60, 62, 64, 65], [69, 69, 71, 71], [72, 72, 72, 74]];
        Note[] notes = [.. bars.SelectMany(static (pitches, bar) => pitches.Select((pitch, index) => N(pitch, (bar * Bar) + (index * Quarter))))];

        (string line, string[] between) = Said(notes, new TickSpan(Tick.Zero, 4 * Bar), new TickSpan(new Tick(4 * Bar), 3 * Bar));

        Assert.Equal("Отличаются: 2., которого во второй нет, и конец: 4. и 7.", line);
        Assert.Equal(["2. есть только в первой", "C → D"], between);
    }
}