using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Projects.Drafts.DraftFixtures;

namespace MotiffLab.MusicCore.Tests.Projects.Drafts;

/// <summary>An accompaniment on a place's chords (brief 4.10.6): the notes of each pattern, the bars it goes in, silence, and what a try of one does with its other changes.</summary>
public class AccompanimentTests
{
    private static readonly AccompanimentChord Am = new(new SpelledName(5, 0), ChordQuality.Minor);

    private static readonly AccompanimentChord E7 = new(new SpelledName(2, 0), ChordQuality.Dominant7);

    /// <summary>Bars of a meter, the first a pickup of <paramref name="pickup"/> ticks when it is given.</summary>
    private static SourceMusic Place(TimeSignature meter, int bars, long pickup = 0)
    {
        List<AssemblyBar> laid = pickup > 0 ? [new AssemblyBar(new TickSpan(Tick.Zero, pickup), meter)] : [];
        for (int bar = 0; bar < bars; bar++)
        {
            laid.Add(new AssemblyBar(new TickSpan(new Tick(pickup + (bar * meter.BarTicks)), meter.BarTicks), meter));
        }

        return new SourceMusic([Note("a", 69, 0, 120)], laid, [new PlaybackTempo(Tick.Zero, 600_000)], [new KeySignature(Tick.Zero, 0, KeyMode.Minor)]);
    }

    private static SourceMusic Built(SourceMusic place, AccompanimentStyle style, params AccompanimentChord[] chords) => Accompaniment.Of(place, new TryAccompaniment(style, chords), Words.English);

    private static string Notes(SourceMusic music) => string.Join(" ", music.Notes.GroupBy(static note => note.Span).Select(static chord => $"{chord.Key.Onset.Value}+{chord.Key.Duration}:{string.Join('/', chord.Select(static note => note.Pitch.MidiNumber))}"));

    [Theory]
    [InlineData(AccompanimentStyle.Boogie, "0+240:45 240+240:48 480+240:52 720+240:54 960+240:55 1200+240:54 1440+240:52 1680+240:48")]
    [InlineData(AccompanimentStyle.Stride, "0+480:45 960+480:40 480+480:52/57/60 1440+480:52/57/60")]
    [InlineData(AccompanimentStyle.Backbeat, "480+480:52/57/60 1440+480:52/57/60")]
    [InlineData(AccompanimentStyle.Alberti, "0+240:45 240+240:52 480+240:48 720+240:52 960+240:45 1200+240:52 1440+240:48 1680+240:52")]
    public void A_bar_of_each_pattern_on_A_minor(AccompanimentStyle style, string notes)
    {
        SourceMusic music = Built(Place(TimeSignature.CommonTime, 1), style, Am);

        Assert.Equal(notes, Notes(music));
        Assert.All(music.Notes, static note => Assert.Equal((Hand.Left, true), (note.Hand!.Value, note.Attribution != Attribution.Imported)));
    }

    [Theory]
    [InlineData(3, 8, 120, "45 52 48 52 48 52")]
    [InlineData(3, 4, 240, "45 52 48 52 48 52")]
    [InlineData(2, 4, 240, "45 52 48 52")]
    [InlineData(5, 4, 240, "45 52 48 52 45 52 48 52 48 52")]
    [InlineData(6, 8, 120, "45 52 48 52 48 52 45 52 48 52 48 52")]
    [InlineData(2, 2, 240, "45 52 48 52 45 52 48 52")]
    public void An_alberti_bass_goes_in_the_places_own_meter(int beats, int unit, long step, string pitches)
    {
        SourceMusic place = Place(new TimeSignature(beats, unit), 1);

        SourceMusic music = Built(place, AccompanimentStyle.Alberti, Am);

        Assert.Equal(place.Bars, music.Bars);
        Assert.Equal(pitches, string.Join(' ', music.Notes.Select(static note => note.Pitch.MidiNumber)));
        Assert.All(music.Notes, note => Assert.Equal(step, note.Span.Duration));
    }

    [Fact]
    public void The_seventh_of_the_chord_is_its_own_and_a_diminished_seventh_goes_up_to_the_octave()
    {
        Assert.Equal([40, 44, 47, 49, 50, 49, 47, 44], Pitches(E7));
        Assert.Equal([40, 44, 47, 49, 51, 49, 47, 44], Pitches(E7 with { Quality = ChordQuality.Major7 }));
        Assert.Equal([40, 43, 46, 49, 52, 49, 46, 43], Pitches(E7 with { Quality = ChordQuality.Diminished7 }));

        static int[] Pitches(AccompanimentChord chord) => [.. Built(Place(TimeSignature.CommonTime, 1), AccompanimentStyle.Boogie, chord).Notes.Select(static note => note.Pitch.MidiNumber)];
    }

    [Fact]
    public void Every_chord_stays_on_the_piano_with_nothing_struck_twice_and_a_hand_that_reaches_it()
    {
        foreach (AccompanimentStyle style in Enum.GetValues<AccompanimentStyle>())
        {
            foreach (ChordQuality quality in Enum.GetValues<ChordQuality>())
            {
                foreach (SpelledName root in KeyReference.Roots)
                {
                    SourceMusic music = Built(Place(TimeSignature.CommonTime, 1), style, new AccompanimentChord(root, quality));

                    Assert.All(music.Notes.GroupBy(static note => note.Span.Onset), static chord =>
                    {
                        int[] pitches = [.. chord.Select(static note => note.Pitch.MidiNumber)];
                        Assert.Equal(pitches.Length, pitches.Distinct().Count());
                        Assert.InRange(pitches.Max() - pitches.Min(), 0, 12);
                    });
                    Assert.All(music.Notes, static note => Assert.InRange(note.Pitch.MidiNumber, 36, 65));
                }
            }
        }
    }

    [Fact]
    public void A_place_in_three_eight_gets_a_four_four_bar_a_bar_its_pickup_as_long_as_it_was_and_a_bar_without_a_chord_silent()
    {
        SourceMusic place = Place(new TimeSignature(3, 8), 3, pickup: 240) with { Tempos = [new PlaybackTempo(Tick.Zero, 600_000), new PlaybackTempo(new Tick(240 + 720 + 360), 700_000)] };

        SourceMusic music = Built(place, AccompanimentStyle.Backbeat, AccompanimentChord.Silence, Am, new AccompanimentChord(null, Unnamed: true), E7);

        Assert.Equal([240L, 1920L, 1920L, 1920L], music.Bars.Select(static bar => bar.Span.Duration));
        Assert.Equal("1/8 + 3 × 4/4", TryFit.Size(place, music, Words.English));
        Assert.Equal([720L, 1680L, 240L + (2 * 1920) + 480, 240L + (2 * 1920) + 1440], music.Notes.Select(static note => note.Span.Onset.Value).Distinct());
        // Half way into the second bar, as it was written.
        Assert.Equal([0L, 240L + 1920 + 960], music.Tempos.Select(static tempo => tempo.At.Value));
    }

    [Fact]
    public void A_pattern_in_four_four_keeps_the_bars_of_a_place_in_it_one_cut_short_too()
    {
        SourceMusic whole = Place(TimeSignature.CommonTime, 2);
        SourceMusic place = whole with { Bars = [whole.Bars[0], new AssemblyBar(new TickSpan(new Tick(1920), 700), TimeSignature.CommonTime)] };

        SourceMusic music = Built(place, AccompanimentStyle.Boogie, Am, Am);

        Assert.Equal(place.Bars, music.Bars);
        Assert.Equal(new Tick(1920 + 700), music.Notes[^1].Span.End);
    }

    [Fact]
    public void Silence_everywhere_and_other_bars_than_its_chords_are_refused()
    {
        SourceMusic place = Place(TimeSignature.CommonTime, 2);

        Assert.Throws<InvalidOperationException>(() => Built(place, AccompanimentStyle.Stride, AccompanimentChord.Silence, AccompanimentChord.Silence));
        Assert.Throws<InvalidOperationException>(() => Built(place, AccompanimentStyle.Stride, Am));
    }

    [Fact]
    public void A_try_reads_back_as_it_was_written_with_its_chords_and_the_assistants_mark()
    {
        TryRecipe recipe = new("v_1") { Accompaniment = new TryAccompaniment(AccompanimentStyle.Stride, [Am, AccompanimentChord.Silence, new AccompanimentChord(null, Unnamed: true), E7]), Assistant = true, Octave = 1 };

        Assert.Equal(recipe, TryRecipe.Of(new DraftVariant("v_2", At, new DraftSource("n_1", Bars(1, 4)), recipe.Provenance(At), Score(4))));
    }

    [Fact]
    public void A_chord_set_in_a_moved_try_sounds_as_it_was_set_and_goes_back_with_the_key()
    {
        Draft draft = Draft.Start("d_1", "Place", At, "pl_1", DraftFixtures.Variant("v_1", Score(2), 1, 2));
        (draft, string id) = Tried(draft, "v_1", new TryChange { Style = AccompanimentStyle.Boogie, Semitones = 2 });
        (draft, id) = Tried(draft, id, new TryChange { Chords = [(1, Am)] });
        Assert.Equal(45, draft.Places[0].Find(id)!.Music.Notes.First(static note => note.Span.Onset.Value == BarLength).Pitch.MidiNumber % 12 + 36);

        (draft, id) = Tried(draft, id, new TryChange { Semitones = 0 });
        Assert.Equal("Gm", TryRecipe.Of(draft.Places[0].Find(id)!)!.Accompaniment!.Chords[1].Symbol);

        static (Draft, string) Tried(Draft draft, string row, TryChange change) => DraftTries.Changed(
            draft, "pl_1", row, recipe => change.On(recipe, "v_1", new MusicalKey(0, KeyMode.Major), () => [E7, E7]), At, Ids, Words.English);
    }
}
