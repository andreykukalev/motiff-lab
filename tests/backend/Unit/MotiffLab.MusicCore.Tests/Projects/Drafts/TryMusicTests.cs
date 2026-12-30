using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Projects.Drafts.DraftFixtures;

namespace MotiffLab.MusicCore.Tests.Projects.Drafts;

/// <summary>What a try's changes make of figures other than Für Elise's: a tied left hand, notes beyond the piano, eighths that go on in 16ths.</summary>
public class TryMusicTests
{
    private const long Eighth = Quarter / 2;

    private static SourceMusic In(int beats, int unit, long end, params Note[] notes) =>
        SourceMusic.Of(notes, new MeterMap([new MeterChange(Tick.Zero, new TimeSignature(beats, unit))]), new Tick(end), [], []);

    private static string Made(SourceMusic start, TryRecipe recipe, Hand? hand = Hand.Left) => string.Join(" ", TryMusic.Of(start, recipe, Words.English).Notes
        .Where(note => note.Hand?.Value == hand)
        .Select(static note => $"{note.Pitch.MidiNumber}@{note.Span.Onset.Value}+{note.Span.Duration}"));

    private static Note Left(string id, int pitch, long onset, long duration) => Note(id, pitch, onset, duration, Hand.Left);

    [Fact]
    public void The_left_hand_held_over_the_bar_line_sounds_in_both_bars_chords()
    {
        SourceMusic tied = In(2, 4, 4 * Quarter, Note("m", 72, 0, 4 * Quarter), Left("a", 48, 0, 4 * Quarter), Left("b", 52, Quarter, 3 * Quarter));

        Assert.Equal("48@0+960 52@0+960 48@960+960 52@960+960", Made(tied, new TryRecipe("v_1") { Pattern = TryPattern.LeftChords }));
        SourceMusic past = tied with { Notes = [.. tied.Notes.Select(static note => note.Id == "a" ? note with { Span = new TickSpan(note.Span.Onset, 9 * Quarter) } : note)] };
        Assert.Equal("48@0+960 52@0+960 48@960+960 52@960+960", Made(past, new TryRecipe("v_1") { Pattern = TryPattern.LeftChords }));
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
        Assert.Equal(named, TryLabels.Changes(new TryRecipe("v_1") { Octave = octave, Semitones = semitones }, In(2, 4, 2 * Quarter), Words.Russian));
}