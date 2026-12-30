using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Projects.Drafts.DraftFixtures;

namespace MotiffLab.MusicCore.Tests.Projects.Drafts;

/// <summary>What a try's changes make of figures other than Für Elise's: a waltz's bass, the piano's last octave, a tied left hand, eighths that go on in 16ths.</summary>
public class TryMusicTests
{
    private const long Eighth = Quarter / 2;

    private static SourceMusic In(int beats, int unit, long end, params Note[] notes) =>
        SourceMusic.Of(notes, new MeterMap([new MeterChange(Tick.Zero, new TimeSignature(beats, unit))]), new Tick(end), [], []);

    private static string Made(SourceMusic start, TryRecipe recipe, Hand? hand = Hand.Left) => string.Join(" ", TryMusic.Of(start, recipe, Words.English).Notes
        .Where(note => note.Hand?.Value == hand)
        .Select(static note => $"{note.Pitch.MidiNumber}@{note.Span.Onset.Value}+{note.Span.Duration}"));

    private static Note Left(string id, int pitch, long onset, long duration) => Note(id, pitch, onset, duration, Hand.Left);

    private static SourceMusic Waltz() => In(3, 4, 6 * Quarter,
        Note("m0", 72, 0, 3 * Quarter), Note("m1", 74, 3 * Quarter, 3 * Quarter),
        Left("b0", 48, 0, Quarter), Left("c0", 52, Quarter, Quarter), Left("d0", 55, Quarter, Quarter), Left("c1", 52, 2 * Quarter, Quarter), Left("d1", 55, 2 * Quarter, Quarter),
        Left("b1", 43, 3 * Quarter, Quarter), Left("c2", 50, 4 * Quarter, Quarter), Left("d2", 59, 4 * Quarter, Quarter), Left("c3", 50, 5 * Quarter, Quarter), Left("d3", 59, 5 * Quarter, Quarter));

    [Fact]
    public void A_waltz_keeps_its_chords_over_the_bass_in_octaves()
    {
        Assert.Equal(
            "36@0+480 48@0+480 52@480+480 55@480+480 52@960+480 55@960+480 31@1440+480 43@1440+480 50@1920+480 59@1920+480 50@2400+480 59@2400+480",
            Made(Waltz(), new TryRecipe("v_1") { Pattern = TryPattern.BassOctaves }));
        Assert.Throws<InvalidOperationException>(() => TryMusic.Of(Waltz(), new TryRecipe("v_1") { Pattern = TryPattern.BassSingle }, Words.English));
    }

    [Fact]
    public void A_left_hand_of_single_notes_is_doubled_with_no_chord_over_it_and_with_no_right_hand()
    {
        Note[] line = [Left("a", 48, 0, Quarter), Left("b", 50, Quarter, Quarter)];

        Assert.Equal("36@0+480 48@0+480 38@480+480 50@480+480", Made(In(2, 4, 2 * Quarter, line), new TryRecipe("v_1") { Pattern = TryPattern.BassOctaves }));
        Assert.Equal("36@0+480 48@0+480 38@480+480 50@480+480", Made(In(2, 4, 2 * Quarter, [.. line, Note("m", 72, 0, 2 * Quarter)]), new TryRecipe("v_1") { Pattern = TryPattern.BassOctaves }));
    }

    [Fact]
    public void The_octave_above_the_last_bass_note_is_not_struck_where_it_sounds_already()
    {
        SourceMusic low = In(2, 4, 2 * Quarter, Note("m", 74, 0, 2 * Quarter), Left("a", 31, 0, Quarter), Left("b", 43, 0, 2 * Quarter), Left("c", 47, 0, 2 * Quarter));
        SourceMusic lowest = low with { Notes = [.. low.Notes.Select(static note => note with { Pitch = new Pitch(note.Pitch.MidiNumber - 7) })] };

        Assert.Equal("24@0+960 36@0+960 40@0+960", Made(lowest, new TryRecipe("v_1") { Pattern = TryPattern.BassOctaves }));
    }

    [Fact]
    public void The_left_hand_held_over_the_bar_line_sounds_in_both_bars_chords()
    {
        SourceMusic tied = In(2, 4, 4 * Quarter, Note("m", 72, 0, 4 * Quarter), Left("a", 48, 0, 4 * Quarter), Left("b", 52, Quarter, 3 * Quarter));

        Assert.Equal("48@0+960 52@0+960 48@960+960 52@960+960", Made(tied, new TryRecipe("v_1") { Pattern = TryPattern.LeftChords }));
        Assert.Equal("48@0+960 52@0+960", Made(In(2, 4, 4 * Quarter, Note("m", 72, 0, 4 * Quarter), Left("a", 48, 0, (2 * Quarter) + 20), Left("b", 52, Quarter, Quarter)), new TryRecipe("v_1") { Pattern = TryPattern.LeftChords }));
    }

    [Fact]
    public void An_even_run_the_hand_leaves_sooner_keeps_its_last_note_in_its_place()
    {
        SourceMusic five = In(2, 4, 2 * Quarter, Note("a", 72, 0, Eighth), Note("b", 74, Eighth, Eighth), Note("c", 76, 2 * Eighth, Eighth), Note("d", 77, 3 * Eighth, Eighth / 2), Note("e", 79, (3 * Eighth) + (Eighth / 2), Eighth / 2));

        Assert.Throws<InvalidOperationException>(() => TryMusic.Of(five, new TryRecipe("v_1") { Rhythm = TryRhythm.Dotted }, Words.English));
        SourceMusic seven = In(4, 4, 4 * Quarter, [.. Enumerable.Range(0, 5).Select(static index => Note($"n{index}", 72 + index, index * Eighth, Eighth)), Note("n5", 77, 5 * Eighth, Eighth / 2), Note("n6", 79, (5 * Eighth) + (Eighth / 2), Eighth / 2)]);
        Assert.Equal("72@0+360 73@360+120 74@480+360 75@840+120 76@960+240 77@1200+120 79@1320+120", Made(seven, new TryRecipe("v_1") { Rhythm = TryRhythm.Dotted }, Hand.Right));
    }

    [Fact]
    public void What_is_written_so_already_is_refused_and_notes_beyond_the_piano_stay_where_nothing_moves_them()
    {
        SourceMusic held = In(2, 4, 2 * Quarter, Note("m", 72, 0, 2 * Quarter), Left("a", 48, 0, 2 * Quarter), Left("b", 52, 0, 2 * Quarter));

        Assert.Equal("“left hand in chords” does not suit this place: it is written so already.",
            Assert.Throws<InvalidOperationException>(() => TryMusic.Of(held, new TryRecipe("v_1") { Pattern = TryPattern.LeftChords }, Words.English)).Message);
        Assert.Equal("110@0+480", Made(In(2, 4, 2 * Quarter, Note("m", 110, 0, Quarter)), new TryRecipe("v_1"), Hand.Right));
        Assert.Throws<InvalidOperationException>(() => TryMusic.Of(In(2, 4, 2 * Quarter, Note("m", 110, 0, Quarter)), new TryRecipe("v_1") { Octave = -1, Semitones = 11 }, Words.English));
    }

    [Theory]
    [InlineData(-1, 12, "")]
    [InlineData(1, 12, "на 2 октавы выше")]
    [InlineData(0, -12, "на октаву ниже")]
    [InlineData(0, 3, "+3 полутона")]
    public void Twelve_semitones_are_named_as_an_octave(int octave, int semitones, string named) =>
        Assert.Equal(named, TryLabels.Changes(new TryRecipe("v_1") { Octave = octave, Semitones = semitones }, Waltz(), Words.Russian));
}