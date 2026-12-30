using System.Globalization;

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

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void A_waltz_bass_in_octaves_is_one_already_and_single_without_the_lower_note(bool melody)
    {
        SourceMusic waltz = In(3, 4, 3 * Quarter,
            [.. melody ? [Note("m", 72, 0, 3 * Quarter)] : Array.Empty<Note>(), Left("o", 36, 0, Quarter), Left("b", 48, 0, Quarter), Left("c", 52, Quarter, Quarter), Left("d", 55, Quarter, Quarter), Left("e", 52, 2 * Quarter, Quarter), Left("f", 55, 2 * Quarter, Quarter)]);
        SourceMusic single = TryMusic.Of(waltz, new TryRecipe("v_1") { Pattern = TryPattern.BassSingle }, Words.English);

        Assert.Throws<InvalidOperationException>(() => TryMusic.Of(waltz, new TryRecipe("v_1") { Pattern = TryPattern.BassOctaves }, Words.English));
        Assert.Equal("48@0+480 52@480+480 55@480+480 52@960+480 55@960+480", Made(single, new TryRecipe("v_1")));
        Assert.Equal("36@0+480 48@0+480 52@480+480 55@480+480 52@960+480 55@960+480", Made(single, new TryRecipe("v_1") { Pattern = TryPattern.BassOctaves }));
    }

    [Fact]
    public void A_bass_held_under_the_hands_own_figure_is_the_bass()
    {
        SourceMusic held = In(3, 4, 3 * Quarter, Left("b", 48, 0, 3 * Quarter), Left("c", 55, 0, Quarter), Left("d", 52, Quarter, Quarter), Left("e", 55, 2 * Quarter, Quarter));

        Assert.Equal("36@0+1440 48@0+1440 55@0+480 52@480+480 55@960+480", Made(held, new TryRecipe("v_1") { Pattern = TryPattern.BassOctaves }));
    }

    /// <summary>The left hand under a melody of whole notes, or alone, in eighths: "48@0+2 52.55@2+2".</summary>
    private static SourceMusic Eighths(int beats, int unit, int bars, string left, bool alone = false)
    {
        int bar = beats * 8 / unit;
        IEnumerable<Note> melody = alone ? [] : Enumerable.Range(0, bars).Select(index => Note($"m{index}", 74 + index, index * bar * Eighth, bar * Eighth));
        IEnumerable<Note> hand = left.Split(' ').SelectMany((attack, index) =>
        {
            string[] parts = attack.Split('@', '+');
            return parts[0].Split('.').Select(pitch => Left($"l{index}_{pitch}", int.Parse(pitch, CultureInfo.InvariantCulture), (long)(double.Parse(parts[1], CultureInfo.InvariantCulture) * Eighth), (long)(double.Parse(parts[2], CultureInfo.InvariantCulture) * Eighth)));
        });
        return In(beats, unit, bars * bar * Eighth, [.. melody, .. hand]);
    }

    private static string InEighths(SourceMusic music, TryPattern pattern) => string.Join(" ", TryMusic.Of(music, new TryRecipe("v_1") { Pattern = pattern }, Words.English).Notes
        .Where(static note => note.Hand?.Value == Hand.Left)
        .GroupBy(static note => note.Span)
        .Select(static attack => string.Create(CultureInfo.InvariantCulture, $"{string.Join('.', attack.Select(static note => note.Pitch.MidiNumber))}@{(double)attack.Key.Onset.Value / Eighth}+{(double)attack.Key.Duration / Eighth}")));

    [Theory]
    [InlineData("Alberti", 4, 4, 1, "48@0+1 55@1+1 52@2+1 55@3+1 48@4+1 55@5+1 52@6+1 55@7+1", "48@0+8")]
    [InlineData("two chords in a bar", 4, 4, 1, "48@0+1 52@1+1 55@2+1 52@3+1 43@4+1 47@5+1 50@6+1 47@7+1", "48@0+4 43@4+4")]
    [InlineData("an inversion", 3, 4, 1, "47@0+1 55@1+1 50@2+1 55@3+1 50@4+1 55@5+1", "43@0+6")]
    [InlineData("after a rest", 3, 4, 1, "45@1+1 52@2+1 57@3+1 52@4+1 57@5+1", "45@1+5")]
    [InlineData("a waltz between arpeggios", 3, 4, 3, "48@0+1 52@1+1 55@2+1 60@3+1 55@4+1 52@5+1 43@6+2 50.59@8+2 50.59@10+2 48@12+1 52@13+1 55@14+1 60@15+1 55@16+1 52@17+1", "48@0+6 43@6+2 50.59@8+2 50.59@10+2 48@12+6")]
    [InlineData("a bass in octaves", 4, 4, 1, "36.48@0+2 35.47@2+2 33.45@4+2 31.43@6+2", "48@0+2 47@2+2 45@4+2 43@6+2")]
    [InlineData("an octave held under a figure", 4, 4, 1, "36.48@0+8 55@2+1 52@3+1 55@4+1", "48@0+8 55@2+1 52@3+1 55@4+1")]
    public void The_bass_in_single_notes_holds_the_root_of_a_clear_broken_chord_and_drops_the_lower_octave(string figure, int beats, int unit, int bars, string left, string single)
    {
        Assert.NotEmpty(figure);
        Assert.Equal(single, InEighths(Eighths(beats, unit, bars, left), TryPattern.BassSingle));
        Assert.Equal(single, InEighths(Eighths(beats, unit, bars, left, alone: true), TryPattern.BassSingle));
    }

    [Theory]
    [InlineData(79, "48@0+6")]
    [InlineData(81, null)]
    [InlineData(74, null)]
    public void Two_tones_a_third_apart_are_a_chord_only_where_the_right_hand_says_so(int melody, string? single)
    {
        SourceMusic written = Eighths(3, 4, 1, "48@0+1 60@1+1 64@2+1");
        SourceMusic music = written with { Notes = [.. written.Notes.Select(note => note.Id == "m0" ? note with { Pitch = new Pitch(melody) } : note)] };

        Assert.Equal(single, Record.Exception(() => InEighths(music, TryPattern.BassSingle)) is null ? InEighths(music, TryPattern.BassSingle) : null);
    }

    [Theory]
    [InlineData("held under a harmony that changes", 3, 4, 1, "43@0+6", "31.43@0+6")]
    [InlineData("a waltz", 3, 4, 1, "48@0+2 52.55@2+2 52.55@4+2", "36.48@0+2 52.55@2+2 52.55@4+2")]
    [InlineData("a waltz on a fifth", 3, 4, 1, "36.43@0+2 52.55@2+2 52.55@4+2", "36.43@0+2 24@0+2 52.55@2+2 52.55@4+2")]
    [InlineData("a stride in tenths", 4, 4, 1, "36.52@0+2 52.55.60@2+2 31.47@4+2 52.55.60@6+2", "24.36.52@0+2 52.55.60@2+2 31.47.43@4+2 52.55.60@6+2")]
    [InlineData("tied into the next bar", 3, 4, 2, "48@0+8 52.55@2+2 52.55@4+2 52.55@8+2 52.55@10+2", "36.48@0+8 52.55@2+2 52.55@4+2 52.55@8+2 52.55@10+2")]
    [InlineData("a note inside the figure", 6, 8, 1, "36@0+1 52.60@1+1 55@2+1 36@3+1 52.60@4+1 55@5+1", "24.36@0+1 52.60@1+1 55@2+1 24.36@3+1 52.60@4+1 55@5+1")]
    [InlineData("a walk in quarters", 4, 4, 1, "48@0+2 52@2+2 55@4+2 57@6+2", "36.48@0+2 40.52@2+2 43.55@4+2 45.57@6+2")]
    [InlineData("a seventh without its third", 4, 4, 1, "50@0+1 55@1+1 53@2+1 55@3+1 50@4+1 55@5+1 53@6+1 55@7+1", "38.50@0+1 55@1+1 53@2+1 55@3+1 38.50@4+1 55@5+1 53@6+1 55@7+1")]
    [InlineData("C and E minor, or C major 7", 6, 8, 1, "48@0+1 52@1+1 55@2+1 59@3+1 55@4+1 52@5+1", "36.48@0+1 52@1+1 55@2+1 59@3+1 55@4+1 52@5+1")]
    [InlineData("uneven", 4, 4, 1, "48@0+1.5 55@1.5+0.5 52@2+1.5 55@3.5+0.5", "36.48@0+1.5 55@1.5+0.5 52@2+1.5 55@3.5+0.5")]
    public void What_is_no_clear_broken_chord_stays_as_written_and_only_its_bass_is_doubled(string figure, int beats, int unit, int bars, string left, string octaves)
    {
        Assert.NotEmpty(figure);
        foreach (bool alone in new[] { false, true })
        {
            SourceMusic music = Eighths(beats, unit, bars, left, alone);
            Assert.Equal(Sorted(octaves), Sorted(InEighths(music, TryPattern.BassOctaves)));
            Assert.Contains("no clear broken chord", Assert.Throws<InvalidOperationException>(() => InEighths(music, TryPattern.BassSingle)).Message, StringComparison.Ordinal);
        }

        static IEnumerable<string> Sorted(string attacks) => attacks.Split(' ').SelectMany(static attack => attack.Split('@')[0].Split('.').Select(pitch => $"{pitch}@{attack.Split('@')[1]}")).Order(StringComparer.Ordinal);
    }

    [Fact]
    public void Of_any_left_hand_no_bar_falls_silent_and_nothing_goes_but_a_figure_and_a_lower_octave()
    {
        string[] bars =
        [
            "48@0+1 55@1+1 52@2+1 55@3+1 48@4+1 55@5+1 52@6+1 55@7+1", "36@0+2 52.55@2+2 43@4+2 52.55@6+2", "36.48@0+4 31.43@4+4", "43@0+12", "41@1+1 45@2+1 48@3+1 53@4+1",
            "48.52.55@0+8", "50@0+1 52@1+1 53@2+1 55@3+1", "45@0+0.5 52@0.5+0.5 57@1+0.5 60@1.5+0.5", "55@4+2 48.52@6+4", "36@0+8 52@1+1 55@2+1 60@3+1",
        ];
        for (int seed = 0; seed < 1000; seed++)
        {
            int[] chosen = [seed % 10, seed / 10 % 10, seed / 100];
            SourceMusic music = Eighths(4, 4, 3, string.Join(" ", chosen.Select((bar, index) => string.Join(" ", bars[bar].Split(' ').Select(attack =>
            {
                string[] parts = attack.Split('@', '+');
                return string.Create(CultureInfo.InvariantCulture, $"{parts[0]}@{double.Parse(parts[1], CultureInfo.InvariantCulture) + (8 * index)}+{parts[2]}");
            })))), alone: seed % 2 == 0);
            music = music with { Notes = [.. music.Notes.Select(static (note, index) => note with { Id = $"n{index}" })] };
            foreach (IReadOnlyList<Note> made in new[] { TryBass.Single(music), TryBass.Octaves(music) })
            {
                HashSet<Note> now = [.. made];
                Assert.Equal(made.Count, made.Select(static note => note.Id).Distinct().Count());
                foreach (TickSpan bar in music.Bars.Take(3).Select(static bar => bar.Span))
                {
                    Note[] was = [.. music.Notes.Where(note => bar.Contains(note.Span.Onset))], gone = [.. was.Except(now)];
                    Note[] here = [.. made.Where(note => bar.Contains(note.Span.Onset))];
                    Assert.Equal(was.Where(static note => note.Hand?.Value == Hand.Left).Select(static note => note.Span.Onset).Min(), here.Where(static note => note.Hand?.Value == Hand.Left).Select(static note => note.Span.Onset).Min());
                    Assert.True(here.Any(static note => note.Id.EndsWith("~b", StringComparison.Ordinal)) || gone.All(lower => now.Any(note => note.Span == lower.Span && note.Pitch.MidiNumber == lower.Pitch.MidiNumber + 12)), $"{seed}: {string.Join(" ", gone.Select(static note => note.Pitch.MidiNumber))}");
                }
            }
        }
    }

    [Fact]
    public void The_octave_above_the_last_bass_note_is_not_struck_where_it_sounds_already()
    {
        SourceMusic low = In(2, 4, 2 * Quarter, Note("m", 74, 0, 2 * Quarter), Left("a", 31, 0, Quarter), Left("b", 43, 0, 2 * Quarter), Left("c", 47, 0, 2 * Quarter));
        SourceMusic lowest = low with { Notes = [.. low.Notes.Select(static note => note with { Pitch = new Pitch(note.Pitch.MidiNumber - 7) })] };

        Assert.Throws<InvalidOperationException>(() => TryMusic.Of(lowest, new TryRecipe("v_1") { Pattern = TryPattern.BassOctaves }, Words.English));
        Assert.Equal("26@0+960 38@0+960", Made(In(2, 4, 2 * Quarter, Left("a", 26, 0, 2 * Quarter)), new TryRecipe("v_1") { Pattern = TryPattern.BassOctaves }));
    }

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
        Assert.Equal(named, TryLabels.Changes(new TryRecipe("v_1") { Octave = octave, Semitones = semitones }, Waltz(), Words.Russian));
}