using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;
using MotiffLab.MusicCore.Variations;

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

        Assert.ThrowsAny<InvalidOperationException>(() => TryMusic.Of(five, new TryRecipe("v_1") { Rhythm = TryRhythm.Dotted }, Words.English));
        SourceMusic seven = In(4, 4, 4 * Quarter, [.. Enumerable.Range(0, 5).Select(static index => Note($"n{index}", 72 + index, index * Eighth, Eighth)), Note("n5", 77, 5 * Eighth, Eighth / 2), Note("n6", 79, (5 * Eighth) + (Eighth / 2), Eighth / 2)]);
        Assert.Equal("72@0+360 73@360+120 74@480+360 75@840+120 76@960+240 77@1200+120 79@1320+120", Made(seven, new TryRecipe("v_1") { Rhythm = TryRhythm.Dotted }, Hand.Right));
    }

    [Fact]
    public void What_is_written_so_already_is_refused_and_notes_beyond_the_piano_stay_where_nothing_moves_them()
    {
        SourceMusic held = In(2, 4, 2 * Quarter, Note("m", 72, 0, 2 * Quarter), Left("a", 48, 0, 2 * Quarter), Left("b", 52, 0, 2 * Quarter));

        Assert.Equal("“left hand in chords” does not suit this place: it is written so already.",
            Assert.ThrowsAny<InvalidOperationException>(() => TryMusic.Of(held, new TryRecipe("v_1") { Pattern = TryPattern.LeftChords }, Words.English)).Message);
        Assert.Equal("110@0+480", Made(In(2, 4, 2 * Quarter, Note("m", 110, 0, Quarter)), new TryRecipe("v_1"), Hand.Right));
        Assert.ThrowsAny<InvalidOperationException>(() => TryMusic.Of(In(2, 4, 2 * Quarter, Note("m", 110, 0, Quarter)), new TryRecipe("v_1") { Octave = -1, Semitones = 11 }, Words.English));
    }

    private static readonly TryRecipe s_octaves = new("v_1") { Pattern = TryPattern.BassOctaves }, s_single = new("v_1") { Pattern = TryPattern.BassSingle };

    private static SourceMusic Waltz(params Note[] lower) => In(3, 4, 3 * Quarter,
        [Note("m", 72, 0, 3 * Quarter), .. lower, Left("b", 48, 0, Quarter), Left("c", 52, Quarter, Quarter), Left("d", 55, Quarter, Quarter), Left("e", 52, 2 * Quarter, Quarter), Left("f", 55, 2 * Quarter, Quarter)]);

    [Fact]
    public void A_waltz_keeps_its_chords_over_a_bass_that_is_doubled_or_single_again()
    {
        const string Single = "48@0+480 52@480+480 55@480+480 52@960+480 55@960+480";
        SourceMusic octaves = Waltz(Left("o", 36, 0, Quarter));

        Assert.Equal("36@0+480 " + Single, Made(Waltz(), s_octaves));
        Assert.Equal(Single, Made(octaves, s_single));
        Assert.ThrowsAny<InvalidOperationException>(() => TryMusic.Of(Waltz(), s_single, Words.English));
        Assert.ThrowsAny<InvalidOperationException>(() => TryMusic.Of(octaves, s_octaves, Words.English));
    }

    [Fact]
    public void A_bass_held_under_the_hands_own_figure_is_the_bass_and_the_last_octave_of_the_piano_doubles_above()
    {
        SourceMusic held = In(3, 4, 3 * Quarter, Left("b", 48, 0, 3 * Quarter), Left("c", 55, 0, Quarter), Left("d", 52, Quarter, Quarter), Left("e", 55, 2 * Quarter, Quarter));

        Assert.Equal("36@0+1440 48@0+1440 55@0+480 52@480+480 55@960+480", Made(held, s_octaves));
        Assert.Equal("26@0+960 38@0+960", Made(In(2, 4, 2 * Quarter, Left("a", 26, 0, 2 * Quarter)), s_octaves));
    }

    [Fact]
    public void A_bar_that_goes_from_the_tonic_to_the_dominant_keeps_both_basses()
    {
        SourceMusic music = In(4, 4, 4 * Quarter, Left("a", 48, 0, Eighth), Left("b", 55, Eighth, Eighth), Left("c", 52, 2 * Eighth, Eighth), Left("d", 55, 3 * Eighth, Eighth), Left("e", 43, 4 * Eighth, 4 * Eighth));

        Assert.Equal("36@0+240 48@0+240 55@240+240 52@480+240 55@720+240 31@960+960 43@960+960", Made(music, s_octaves));
    }

    /// <summary>Both hands of a bar of 2/4 in eighths, the left's second and fourth in chords after rests.</summary>
    private static SourceMusic OffBeats() => In(2, 4, 2 * Quarter,
        [.. Enumerable.Range(0, 4).Select(static index => Note($"n{index}", 72 + index, index * Eighth, Eighth)), Left("a", 48, Eighth, Eighth), Left("b", 48, 3 * Eighth, Eighth)]);

    [Theory]
    [InlineData(TryRhythm.Dotted, "72@0+360 73@360+120 74@480+360 75@840+120", "48@360+120 48@840+120")]
    [InlineData(TryRhythm.Swing, "72@0+320 73@320+160 74@480+320 75@800+160", "48@320+160 48@800+160")]
    public void What_the_left_hand_strikes_with_a_note_that_moves_goes_along_and_even_brings_both_back(TryRhythm rhythm, string right, string left)
    {
        SourceMusic made = TryMusic.Of(OffBeats(), new TryRecipe("v_1") { Rhythm = rhythm }, Words.English);

        Assert.Equal((right, left), (Made(made, new TryRecipe("v_1"), Hand.Right), Made(made, new TryRecipe("v_1"))));
        SourceMusic back = TryMusic.Of(made, new TryRecipe("v_1") { Rhythm = TryRhythm.Straight }, Words.English);
        Assert.True(TryLane.SameNotes(OffBeats().Notes, back.Notes));
        Assert.ThrowsAny<InvalidOperationException>(() => TryMusic.Of(back, new TryRecipe("v_1") { Rhythm = TryRhythm.Straight }, Words.English));
    }

    [Fact]
    public void Held_chords_a_bar_apart_are_no_uneven_pair()
    {
        SourceMusic music = In(3, 8, 6 * Eighth, Left("a", 48, 0, 3 * Eighth), Left("b", 45, 3 * Eighth, 3 * Eighth));

        Assert.Throws<TryRefusedException>(() => TryMusic.Of(music, new TryRecipe("v_1") { Rhythm = TryRhythm.Straight }, Words.English));
    }

    [Fact]
    public void Sixteenths_under_even_eighths_stay_where_they_are()
    {
        SourceMusic music = In(2, 4, 2 * Quarter, [.. Enumerable.Range(0, 4).Select(static index => Note($"n{index}", 72 + index, index * Eighth, Eighth)), .. Enumerable.Range(0, 8).Select(static index => Left($"l{index}", 48 + index, index * Eighth / 2, Eighth / 2))]);

        Assert.Equal(Made(music, new TryRecipe("v_1")), Made(music, new TryRecipe("v_1") { Rhythm = TryRhythm.Swing }));
    }

    [Fact]
    public void An_eighth_earlier_or_later_the_right_hand_goes_round_the_place_and_the_left_stays()
    {
        SourceMusic music = In(2, 4, 2 * Quarter, Note("a", 72, 0, Eighth), Note("b", 74, Eighth, 2 * Eighth), Note("c", 76, 3 * Eighth, Eighth), Left("l", 48, 0, 2 * Quarter));

        Assert.Equal("74@0+480 76@480+240 72@720+240", Made(music, new TryRecipe("v_1") { Rhythm = TryRhythm.Earlier }, Hand.Right));
        Assert.Equal("76@0+240 72@240+240 74@480+480", Made(music, new TryRecipe("v_1") { Rhythm = TryRhythm.Later }, Hand.Right));
        Assert.Equal("48@0+960", Made(music, new TryRecipe("v_1") { Rhythm = TryRhythm.Later }));
        SourceMusic held = In(2, 4, 2 * Quarter, Note("a", 72, 0, 2 * Quarter));
        Assert.Equal(("72@0+720", "72@240+720"), (Made(held, new TryRecipe("v_1") { Rhythm = TryRhythm.Earlier }, Hand.Right), Made(held, new TryRecipe("v_1") { Rhythm = TryRhythm.Later }, Hand.Right)));
    }

    [Fact]
    public void A_simpler_run_ends_with_the_place_and_still_goes_an_eighth_later()
    {
        SourceMusic run = In(2, 4, 2 * Quarter, [.. Enumerable.Range(0, 16).Select(static at => Note($"n_{at + 1}", 72 + (at % 5), at * 60, 60, Hand.Right))]);

        Assert.All(TryMusic.Of(run, new TryRecipe("v_1") { Pattern = TryPattern.Simpler }, Words.English).Notes, note => Assert.True(note.Span.End <= run.End));
        Assert.NotEmpty(TryMusic.Of(run, new TryRecipe("v_1") { Pattern = TryPattern.Simpler, Rhythm = TryRhythm.Later }, Words.English).Notes);
    }

    [Fact]
    public void A_change_that_only_the_rhythm_chosen_refuses_says_it_is_the_rhythm()
    {
        SourceMusic music = In(2, 4, 2 * Quarter,
            [Note("r", 76, 0, 2 * Quarter, Hand.Right), .. Enumerable.Range(0, 4).Select(static at => Left($"l_{at}", 48 + at, at * Quarter / 2, Quarter / 2))]);
        var offers = new TryOffers(new TryRecipe("v_1") { Rhythm = TryRhythm.Dotted }, music, Words.English);

        Assert.Contains("“dotted” does not suit", offers.Patterns().Single(static each => each.Change == TryPattern.LeftChords).Reason, StringComparison.Ordinal);
        Assert.Equal("no grace notes or trills sound here", offers.WithoutOrnaments().Reason);
    }

    [Fact]
    public void Only_the_rhythm_is_each_hand_on_the_outer_note_it_starts_with_over_the_rhythm_chosen()
    {
        SourceMusic music = In(2, 4, 2 * Quarter, [.. OffBeats().Notes, Note("top", 79, 0, 2 * Quarter)]);

        Assert.Equal("79@0+240 79@240+240 79@480+240 79@720+240", Made(music, new TryRecipe("v_1") { RhythmOnly = true }, Hand.Right));
        Assert.Equal("72@0+360 72@360+120 72@480+360 72@840+120", Made(OffBeats(), new TryRecipe("v_1") { RhythmOnly = true, Rhythm = TryRhythm.Dotted }, Hand.Right));
        SourceMusic one = In(2, 4, 2 * Quarter, Note("a", 72, 0, Quarter), Note("b", 72, Quarter, Quarter));
        Assert.Throws<TryRefusedException>(() => TryMusic.Of(one, new TryRecipe("v_1") { RhythmOnly = true }, Words.English));
    }

    [Theory]
    [InlineData(OrnamentKind.Mordent)]
    [InlineData(OrnamentKind.LowerMordent)]
    [InlineData(OrnamentKind.Turn)]
    [InlineData(OrnamentKind.Trill)]
    [InlineData(OrnamentKind.GraceAbove)]
    [InlineData(OrnamentKind.GraceBelow)]
    internal void Without_ornaments_each_that_music_core_adds_gives_its_note_back(OrnamentKind kind)
    {
        SourceMusic plain = In(2, 4, 2 * Quarter, Note("a", 72, 0, Quarter), Note("b", 76, Quarter, Quarter), Left("l", 48, 0, 2 * Quarter));
        var context = new VariationContext(new TickSpan(Tick.Zero, 2 * Quarter), new HashSet<KeepProperty>(), Meter: plain.Meter, Words: Words.English);
        SourceMusic ornamented = plain with { Notes = [.. Ornament.Instance.Apply(plain.Notes, context, new OrnamentParameters(kind)).Notes] };

        Assert.False(TryLane.SameNotes(plain.Notes, ornamented.Notes));
        Assert.Equal("72@0+480 76@480+480", Made(ornamented, new TryRecipe("v_1") { Ornaments = false }, Hand.Right));
    }

    [Fact]
    public void A_grace_note_before_the_beat_goes_and_its_note_stays_and_a_fast_run_is_no_ornament()
    {
        const long Grace = Quarter / 8;
        SourceMusic before = In(2, 4, 2 * Quarter, Note("a", 72, 0, Quarter - Grace), Note("g", 74, Quarter - Grace, Grace), Note("b", 76, Quarter, Quarter));
        SourceMusic trill = In(2, 4, 2 * Quarter, [.. Enumerable.Range(0, 8).Select(static index => Note($"t{index}", 74 - (index % 2 * 2), index * Grace, Grace)), Note("b", 79, Quarter, Quarter)]);
        SourceMusic scale = In(2, 4, 2 * Quarter, [.. Enumerable.Range(0, 8).Select(static index => Note($"s{index}", 60 + (2 * index), index * Grace, Grace)), Note("b", 76, Quarter, Quarter)]);

        Assert.Equal("72@0+420 76@480+480", Made(before, new TryRecipe("v_1") { Ornaments = false }, Hand.Right));
        Assert.Equal("72@0+480 79@480+480", Made(trill, new TryRecipe("v_1") { Ornaments = false }, Hand.Right));
        Assert.ThrowsAny<InvalidOperationException>(() => TryMusic.Of(scale, new TryRecipe("v_1") { Ornaments = false }, Words.English));
    }

    [Theory]
    [InlineData(-1, 12, "")]
    [InlineData(1, 12, "на 2 октавы выше")]
    [InlineData(0, -12, "на октаву ниже")]
    [InlineData(0, 3, "+3 полутона")]
    public void Twelve_semitones_are_named_as_an_octave(int octave, int semitones, string named) =>
        Assert.Equal(named, TryLabels.Changes(new TryRecipe("v_1") { Octave = octave, Semitones = semitones }, In(2, 4, 2 * Quarter), Words.Russian));
}