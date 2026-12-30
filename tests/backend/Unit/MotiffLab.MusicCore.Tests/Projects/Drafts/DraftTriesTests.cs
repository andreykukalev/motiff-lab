using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Projects.Drafts.DraftFixtures;

namespace MotiffLab.MusicCore.Tests.Projects.Drafts;

/// <summary>The rules of a draft's tries apart from the facade: older drafts' rows, a later build's try, an accompaniment's bars, and what stands in the piece.</summary>
public class DraftTriesTests
{
    private static Draft Tried(Draft draft, string row, Func<TryRecipe, TryRecipe> change) => DraftTries.Changed(draft, "pl_1", row, change, At, Ids, Words.English).Draft;

    private static Draft Written(SourceMusic? music = null) => Draft.Start("d_1", "Place", At, "pl_1", DraftFixtures.Variant("v_1", music ?? Score(), 1, 4));

    private static TryLane Lane(Draft draft, string row) => DraftTries.Lane(draft, draft.Places[0], DraftTries.Rows(draft, draft.Places[0]).Single(each => each.Id == row));

    [Fact]
    public void What_the_steps_of_an_older_draft_made_is_its_first_row_and_a_try_may_start_from_it()
    {
        Draft taken = DraftTakes.Take(Drafted(Octaves()), "pl_1", 1, null, At);

        Assert.Equal([TryRecipe.Result, "v_2"], DraftTries.Rows(taken, taken.Places[0]).Select(static row => row.Id));

        Draft tried = Tried(taken, TryRecipe.Result, static recipe => recipe with { Semitones = 2 });
        DraftVariant made = tried.Places[0].Variants[^1];
        Assert.Equal(taken.ResultOf("pl_1").Music.Notes.Select(static note => note.Pitch.MidiNumber + 2), made.Music.Notes.Select(static note => note.Pitch.MidiNumber));
        Assert.Equal(taken.Steps, tried.Steps);
        // A try is not a source of приёмы: the older draft's count of them stays.
        Assert.Equal(taken.Tally(), tried.Tally());
    }

    [Fact]
    public void A_try_of_a_later_build_is_shown_and_neither_changed_nor_lost()
    {
        var later = new DraftVariant("v_2", At, new DraftSource("n_1", Bars(1, 4)), new NotesProvenance(NotesProvenance.Variation) { ParamsJson = """{"try": {"from": "v_1", "rhythm": "swing"}}""" }, Score(4));
        Draft draft = Written().With(later, DraftDrop.Variant, "pl_1");

        Assert.Null(DraftTries.Rows(draft, draft.Places[0]).Single().Recipe);
        Assert.Throws<InvalidOperationException>(() => Tried(draft, "v_2", static recipe => recipe with { Octave = 1 }));
        Assert.Equal(later, DraftTries.Rebuilt(draft, "pl_1").Places[0].Variants[1]);
    }

    [Theory]
    [InlineData("""{"try": {"rhythm": "dotted"}}""")]
    [InlineData("""{"try": {"from": "v_1", "octave": "up"}}""")]
    [InlineData("""{"try": {"from": "v_1", "octave": 9}}""")]
    [InlineData("""{"try": {"from": "v_1", "meter": [6]}}""")]
    [InlineData("""{"try": {"from": "v_1", "rhythm": "otherMeter"}}""")]
    [InlineData("""{"try": {"from": "v_1", "name": 3}}""")]
    [InlineData("""{"try": 1}""")]
    public void A_recipe_that_cannot_be_read_is_none_and_the_try_still_is_one(string made)
    {
        var variant = new DraftVariant("v_2", At, new DraftSource("n_1", Bars(1, 4)), new NotesProvenance(NotesProvenance.Variation) { ParamsJson = made }, Score(4));

        Assert.True(TryRecipe.IsTry(variant));
        Assert.Null(TryRecipe.Of(variant));
    }

    [Fact]
    public void An_accompaniment_stands_bar_under_bar_whatever_its_meter_and_so_does_a_try_from_it()
    {
        MeterMap waltz = new([new MeterChange(Tick.Zero, new TimeSignature(3, 4))]);
        SourceMusic three = SourceMusic.Of([Note("b0", 48, 0, 480), Note("b1", 48, 1440, 480)], waltz, new Tick(4 * 1440), [], []);
        var stride = new DraftVariant("v_2", At, new DraftSource("n_1", Bars(1, 4)), new NotesProvenance(NotesProvenance.Variation) { ParamsJson = """{"accompaniment": "stride"}""" }, three);
        Draft draft = Tried(Written().With(stride, DraftDrop.Variant, "pl_1"), "v_2", static recipe => recipe with { Octave = 1 });

        foreach (string row in new[] { "v_2", "v_0003" })
        {
            TryLane lane = Lane(draft, row);
            Assert.Equal((LaneTime.Bars, 4), (lane.Time, lane.Bars.Count));
            Assert.Equal((2, new Tick(1440), new Tick(BarLength), new Tick(2 * BarLength)), (lane.Bars[1].Number, lane.Bars[1].Bar.Span.Onset, lane.Bars[1].At!.Value, lane.Bars[1].AtEnd!.Value));
        }

        Assert.Equal(LaneTime.Own, Lane(Tried(draft, "v_0003", static recipe => recipe with { Rhythm = TryRhythm.Longer }), "v_0003").Time);
    }

    [Fact]
    public void Bars_put_in_correspond_to_nothing_and_the_row_goes_at_its_own_pace()
    {
        Draft draft = Drafted(WithABarAdded(4));

        TryLane lane = Lane(draft, "v_2");

        Assert.Equal((LaneTime.Own, 9), (lane.Time, lane.Bars.Count));
        Assert.All(lane.Bars, static bar => Assert.Null(bar.At));
        Assert.Empty(lane.Differences);
        Assert.Equal("The piece has 8 × 4/4 here. This try is heard and played in the draft; it will not stand in the piece.", TryFit.Reason(draft.Places[0].BaseVariant.Music, draft.Places[0].Variants[1].Music, Words.English));
    }

    [Fact]
    public void A_pickup_and_a_cut_bar_are_named_where_the_size_would_read_the_same()
    {
        SourceMusic whole = Score(4), cut = whole with { Bars = [.. whole.Bars.Take(3), whole.Bars[3] with { Span = new TickSpan(whole.Bars[3].Span.Onset, BarLength / 2) }] };
        MeterMap pickup = new([new MeterChange(Tick.Zero, TimeSignature.CommonTime)], 480);
        SourceMusic up = SourceMusic.Of([Note("n0", 60, 0, 480)], pickup, new Tick(480 + (2 * BarLength)), [], []);

        Assert.Equal("4 × 4/4", TryFit.Size(cut, cut, Words.Russian));
        Assert.Equal("3 × 4/4 + 2/4", TryFit.Size(whole, cut, Words.Russian));
        Assert.Equal("1/4 + 2 × 4/4", TryFit.Size(up, up, Words.Russian));
        Assert.Equal("В пьесе здесь 3 × 4/4 + 2/4. Эту пробу слушают и играют в черновике, в пьесу она не встанет.", TryFit.Reason(cut, whole, Words.Russian));
    }

    [Fact]
    public void A_pickup_stays_one_twice_as_long_half_as_long_and_in_another_meter()
    {
        MeterMap pickup = new([new MeterChange(Tick.Zero, TimeSignature.CommonTime)], 480);
        SourceMusic up = SourceMusic.Of([Note("n0", 60, 0, 480)], pickup, new Tick(480 + (2 * BarLength)), [], []);

        Assert.Equal([960, 1920, 1920, 1920, 1920], TryBars.Longer(up.Bars).Select(static bar => bar.Span.Duration));
        Assert.Equal([240, 1920], TryBars.Shorter(up.Bars).Select(static bar => bar.Span.Duration));
        Assert.Equal([480, 1440, 1440, 960], TryBars.InMeter(up, new TimeSignature(3, 4)).Select(static bar => bar.Span.Duration));
    }

    [Fact]
    public void A_place_stands_in_the_piece_only_where_its_own_notes_still_have_its_bars()
    {
        DraftVariant written = Variant("v_1", Score(), 3, 6);

        Assert.Equal((Bars(3, 6), null), TryFit.InPiece(written, Score(), "n_1", Words.English));
        Assert.NotNull(TryFit.InPiece(written, Score(), "n_2", Words.English).Reason);
        Assert.NotNull(TryFit.InPiece(written, Score(5), "n_1", Words.English).Reason);
        DraftVariant elsewhere = DraftFragment.Variant("v_1", At, Score(), Bars(3, 6), DraftPart.All, "n_1", Read, project: "p_2");
        Assert.NotNull(TryFit.InPiece(elsewhere, Score(), "n_1", Words.English).Reason);
    }
}