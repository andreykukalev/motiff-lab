using System.Globalization;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Projects.Drafts.DraftFixtures;

namespace MotiffLab.MusicCore.Tests.Projects.Drafts;

/// <summary>«Бас октавами» and «Бас одной нотой» of a try over broken chords, a waltz and what is neither.</summary>
public class TryBassTests
{
    private const long Eighth = Quarter / 2;

    /// <summary>The left hand under a melody of whole bars, in eighths: "48@0+2 52.55@2+2".</summary>
    private static SourceMusic Eighths(int beats, int unit, string left, bool melody = true, int bars = 1)
    {
        long bar = beats * 8 / unit * Eighth;
        IEnumerable<Note> hand = left.Split(' ').SelectMany(static (attack, index) =>
        {
            string[] parts = attack.Split('@', '+');
            return parts[0].Split('.').Select(pitch => Note($"l{index}_{pitch}", int.Parse(pitch, CultureInfo.InvariantCulture), At(parts[1]), At(parts[2]), Hand.Left));
        });
        Note[] notes = [.. Enumerable.Range(0, melody ? bars : 0).Select(index => Note($"m{index}", 84 + index, index * bar, bar, Hand.Right)), .. hand];
        return SourceMusic.Of(notes, new MeterMap([new MeterChange(Tick.Zero, new TimeSignature(beats, unit))]), new Tick(bars * bar), [], []);
    }

    private static long At(string eighths) => (long)(double.Parse(eighths, CultureInfo.InvariantCulture) * Eighth);

    private static string InEighths(IEnumerable<Note> notes) => string.Join(" ", notes.Where(static note => note.Hand?.Value == Hand.Left)
        .GroupBy(static note => note.Span).OrderBy(static each => each.Key.Onset).ThenBy(static each => each.Min(static note => note.Pitch.MidiNumber))
        .Select(static each => string.Create(CultureInfo.InvariantCulture, $"{string.Join('.', each.Select(static note => note.Pitch.MidiNumber).Order())}@{(double)each.Key.Onset.Value / Eighth}+{(double)each.Key.Duration / Eighth}")));

    [Theory]
    [InlineData("Alberti", 4, 4, "48@0+1 55@1+1 52@2+1 55@3+1 48@4+1 55@5+1 52@6+1 55@7+1", "48@0+8", "36.48@0+1 55@1+1 52@2+1 55@3+1 36.48@4+1 55@5+1 52@6+1 55@7+1")]
    [InlineData("in inversion", 4, 4, "50@0+1 55@1+1 53@2+1 55@3+1 50@4+1 55@5+1 53@6+1 55@7+1", "50@0+8", "38.50@0+1 55@1+1 53@2+1 55@3+1 38.50@4+1 55@5+1 53@6+1 55@7+1")]
    [InlineData("a second bass above the first", 4, 4, "47@0+1 55@1+1 50@2+1 55@3+1 48@4+1 55@5+1 52@6+1 55@7+1", "47@0+4 48@4+4", "35.47@0+1 55@1+1 50@2+1 55@3+1 36.48@4+1 55@5+1 52@6+1 55@7+1")]
    [InlineData("a second bass inside one chord", 4, 4, "48@0+1 55@1+1 52@2+1 55@3+1 52@4+1 60@5+1 55@6+1 60@7+1", "48@0+4 52@4+4", "36.48@0+1 55@1+1 52@2+1 55@3+1 40.52@4+1 60@5+1 55@6+1 60@7+1")]
    [InlineData("G7 over G, then over B", 4, 4, "43@0+1 50@1+1 47@2+1 50@3+1 47@4+1 53@5+1 50@6+1 53@7+1", "43@0+4 47@4+4", "31.43@0+1 50@1+1 47@2+1 50@3+1 35.47@4+1 53@5+1 50@6+1 53@7+1")]
    [InlineData("the tonic, then the dominant held", 4, 4, "48@0+1 55@1+1 52@2+1 55@3+1 43@4+4", "48@0+4 43@4+4", "36.48@0+1 55@1+1 52@2+1 55@3+1 31.43@4+4")]
    [InlineData("in triplets of a slower beat", 6, 8, "45@0+1 52@1+1 57@2+1 43@3+1 50@4+1 59@5+1", "45@0+3 43@3+3", "33.45@0+1 52@1+1 57@2+1 31.43@3+1 50@4+1 59@5+1")]
    [InlineData("its bass written in octaves", 4, 4, "36.48@0+1 55@1+1 60@2+1 64@3+1", "48@0+8", "36.48@0+1 55@1+1 60@2+1 64@3+1")]
    [InlineData("after a rest", 3, 4, "45@1+1 52@2+1 57@3+1 52@4+1 57@5+1", "45@1+5", "33.45@1+1 52@2+1 57@3+1 52@4+1 57@5+1")]
    [InlineData("then a quarter over it", 4, 4, "48@0+0.5 52@0.5+0.5 55@1+0.5 60@1.5+0.5 60@4+2", "48@0+4 60@4+2", "36.48@0+0.5 52@0.5+0.5 55@1+0.5 60@1.5+0.5 60@4+2")]
    public void A_broken_chord_is_held_as_its_bass_or_has_its_bass_doubled(string figure, int beats, int unit, string left, string single, string octaves)
    {
        Assert.NotEmpty(figure);
        SourceMusic music = Eighths(beats, unit, left);

        Assert.Equal(single, InEighths(TryBass.Single(music, figures: true)));
        Assert.Equal(octaves, InEighths(TryBass.Octaves(music, figures: true)));
    }

    [Theory]
    [InlineData("a waltz", 3, 4, "48@0+2 52.55@2+2 52.55@4+2", "36.48@0+2 52.55@2+2 52.55@4+2")]
    [InlineData("held under the figure", 4, 4, "36@0+8 52@1+1 55@2+1 60@3+1 55@4+1", "24.36@0+8 52@1+1 55@2+1 60@3+1 55@4+1")]
    [InlineData("a walk in quarters", 4, 4, "48@0+2 52@2+2 55@4+2 57@6+2", "36.48@0+2 40.52@2+2 43.55@4+2 45.57@6+2")]
    [InlineData("an arpeggio that arrives", 4, 4, "48@0+1 52@1+1 55@2+1 60@3+5", "36.48@0+1 52@1+1 55@2+1 60@3+5")]
    [InlineData("a figure up over a bass of its own", 4, 4, "36@0+1 60@2+1 64@3+1 67@4+1 64@5+1", "24.36@0+1 60@2+1 64@3+1 67@4+1 64@5+1")]
    [InlineData("a voice held over the figure", 4, 4, "48@0+1 60@1+4 55@2+1 52@3+1 55@4+1", "36.48@0+1 60@1+4 55@2+1 52@3+1 55@4+1")]
    [InlineData("a run into a chord", 4, 4, "48@0+1 52@1+1 55@2+1 45.52@3+5", "36.48@0+1 52@1+1 55@2+1 33.45.52@3+5")]
    [InlineData("a bass moving under a held note", 3, 4, "48@0+0.5 53@0.5+0.5 51@1+0.5 53@1.5+0.5 48@2+0.5 53@2.5+0.5 46@3+0.5 53@3.5+0.5 45@4+0.5 53@4.5+0.5 48@5+0.5 53@5.5+0.5",
        "36.48@0+0.5 53@0.5+0.5 51@1+0.5 53@1.5+0.5 36.48@2+0.5 53@2.5+0.5 34.46@3+0.5 53@3.5+0.5 33.45@4+0.5 53@4.5+0.5 36.48@5+0.5 53@5.5+0.5")]
    public void What_is_no_clear_broken_chord_stays_as_written(string figure, int beats, int unit, string left, string octaves)
    {
        Assert.NotEmpty(figure);
        SourceMusic music = Eighths(beats, unit, left);

        Assert.Equal(left, InEighths(TryBass.Single(music, figures: true)));
        Assert.Equal(octaves, InEighths(TryBass.Octaves(music, figures: true)));
    }

    [Fact]
    public void A_held_bass_ends_with_its_figure_where_both_hands_then_rest()
    {
        const string Left = "48@0+1 52@1+1 55@2+1 60@3+1";

        Assert.Equal("48@0+4", InEighths(TryBass.Single(Eighths(4, 4, Left, melody: false), figures: true)));
        Assert.Equal("48@0+8", InEighths(TryBass.Single(Eighths(4, 4, Left), figures: true)));
    }

    [Fact]
    public void A_figure_that_rings_into_the_next_bar_stays_as_written()
    {
        SourceMusic music = Eighths(2, 4, "48@0+1 52@1+1 55@2+1 60@3+1.5 48@6+2", bars: 2);

        Assert.Equal(InEighths(music.Notes), InEighths(TryBass.Single(music, figures: true)));
    }

    [Fact]
    public void Of_any_left_hand_no_bar_falls_silent_and_nothing_goes_but_a_broken_chord_and_a_lower_octave()
    {
        string[] bars =
        [
            "48@0+1 55@1+1 52@2+1 55@3+1 48@4+1 55@5+1 52@6+1 55@7+1", "36@0+2 52.55@2+2 43@4+2 52.55@6+2", "36.48@0+4 31.43@4+4", "43@0+12", "41@1+1 45@2+1 48@3+1 53@4+1",
            "48.52.55@0+8", "50@0+1 52@1+1 53@2+1 55@3+1", "45@0+0.5 52@0.5+0.5 57@1+0.5 60@1.5+0.5", "55@4+2 48.52@6+4", "36@0+8 52@1+1 55@2+1 60@3+1",
        ];
        for (int seed = 0; seed < 1000; seed++)
        {
            int[] chosen = [seed % 10, seed / 10 % 10, seed / 100];
            SourceMusic music = Eighths(4, 4, string.Join(" ", chosen.Select((bar, index) => Later(bars[bar], 8 * index))), melody: seed % 2 == 0, bars: 3);
            foreach (IReadOnlyList<Note> made in new[] { TryBass.Single(music, figures: true), TryBass.Octaves(music, figures: true) })
            {
                Assert.Equal(made.Count, made.Select(static note => note.Id).Distinct().Count());
                Assert.All(music.Notes.Except(made), gone => Assert.Contains(made, note => note.Span.Onset <= gone.Span.Onset && note.Span.End >= gone.Span.End
                    && (note.Id.EndsWith("~b", StringComparison.Ordinal) || (note.Span == gone.Span && note.Pitch.MidiNumber == gone.Pitch.MidiNumber + 12))));
                Assert.All(music.Notes.Where(static note => note.Hand?.Value == Hand.Right), note => Assert.Contains(note, made));
            }

            Assert.Empty(music.Notes.Except(TryBass.Octaves(music, figures: true)));
        }
    }

    /// <summary>A bar whose bass is written in octaves, then an Alberti bar.</summary>
    private static SourceMusic OctavesThenAlberti() => Eighths(4, 4, "36.48@0+4 31.43@4+4 48@8+1 55@9+1 52@10+1 55@11+1 48@12+1 55@13+1 52@14+1 55@15+1", bars: 2);

    private static TryRecipe? FromFile(string made) => TryRecipe.Of(new DraftVariant("v_2", s_made, new DraftSource("n_1", Bars(1, 2)), new TryRecipe("v_1").Provenance(s_made) with { ParamsJson = made }, OctavesThenAlberti()));

    private static readonly DateTimeOffset s_made = new(2026, 12, 31, 5, 0, 0, TimeSpan.Zero);

    [Fact]
    public void A_try_of_build_1_37_keeps_its_notes_and_what_was_changed_in_them_by_hand()
    {
        SourceMusic music = OctavesThenAlberti();
        TryRecipe old = FromFile("""{"try": {"from": "v_1", "pattern": "bassSingle"}}""")!;
        const string Alberti = "48@8+1 55@9+1 52@10+1 55@11+1 48@12+1 55@13+1 52@14+1 55@15+1";
        Assert.Equal("48@0+4 43@4+4 " + Alberti, InEighths(TryMusic.Of(music, old, Words.English).Notes));

        TryRecipe once = old with { Edits = TryNotes.Of(old, music, Words.English).Change("l3_55", 57, null, null) };
        TryRecipe changed = once with { Edits = TryNotes.Of(once, music, Words.English).Change("l4_52", 53, null, null) };
        TryRecipe read = FromFile(changed.Provenance(s_made).ParamsJson!)!;
        TryRecipe moved = new TryChange { Octave = 1, Pattern = TryPattern.BassSingle }.On(read, "v_1", MusicalKey.CMajor, static () => []);

        Assert.Equal(["l3_55", "l4_52"], TryNotes.Of(moved, music, Words.English).Changed().Select(static each => each.Id));
        Assert.Contains("69@9+1 65@10+1", InEighths(TryMusic.Of(music, moved, Words.English).Notes), StringComparison.Ordinal);
        TryRecipe undone = moved with { Edits = once.Edits };
        Assert.Contains("69@9+1 64@10+1", InEighths(TryMusic.Of(music, undone, Words.English).Notes), StringComparison.Ordinal);
        Assert.Null(new TryOffers(moved, music, Words.English).Patterns().Single(static each => each.Change == TryPattern.BassSingle).Reason);
    }

    [Fact]
    public void A_pattern_of_the_bass_chosen_now_reads_broken_chords_and_says_so_in_the_file()
    {
        TryRecipe old = FromFile("""{"try": {"from": "v_1", "pattern": "bassOctaves"}}""")!;
        TryRecipe now = new TryChange { Pattern = TryPattern.BassSingle }.On(old, "v_1", MusicalKey.CMajor, static () => []);

        Assert.False(old.Figures);
        Assert.Equal("48@0+4 43@4+4 48@8+8", InEighths(TryMusic.Of(OctavesThenAlberti(), now, Words.English).Notes));
        Assert.Equal(now, FromFile(now.Provenance(s_made).ParamsJson!));
        Assert.Contains("\"figures\":true", now.Provenance(s_made).ParamsJson, StringComparison.Ordinal);
        Assert.DoesNotContain("figures", old.Provenance(s_made).ParamsJson, StringComparison.Ordinal);
        Assert.False(now.In(TryPattern.LeftChords).Figures);
    }

    private static string Later(string bar, int by) => string.Join(" ", bar.Split(' ').Select(attack =>
    {
        string[] parts = attack.Split('@', '+');
        return string.Create(CultureInfo.InvariantCulture, $"{parts[0]}@{double.Parse(parts[1], CultureInfo.InvariantCulture) + by}+{parts[2]}");
    }));
}