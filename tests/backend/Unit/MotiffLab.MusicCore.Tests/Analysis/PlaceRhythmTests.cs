using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// How the rhythm of a place is made (brief 4.6.9; canvas B-45): the patterns its bars go by when one repeats, and its
/// syncopations; a place with neither answers neither.
/// </summary>
public class PlaceRhythmTests
{
    private static readonly MeterMap s_threeFour = new([new MeterChange(Tick.Zero, new TimeSignature(3, 4))]);

    /// <summary>Bars of 3/4, each given by where its onsets fall from the bar line.</summary>
    private static (Note[] Notes, MotifSelection Selection) Bars(params long[][] bars)
    {
        Note[] notes = [.. bars.SelectMany((onsets, bar) => onsets.Select((onset, i) => ImportedNote.Of($"n{bar}_{i}", 60 + i, (bar * 1440) + onset, 120)))];
        return (notes, MotifSelector.Select(notes, s_threeFour, TickSpan.FromBounds(Tick.Zero, new Tick(bars.Length * 1440L)), SelectionFilter.All));
    }

    private static readonly long[] s_quarterAndEighths = [0, 480, 720, 960, 1200];
    private static readonly long[] s_quarters = [0, 480, 960];

    [Fact]
    public void Bars_with_the_same_rhythm_are_one_pattern_named_by_its_bars_and_written_in_note_signs()
    {
        (Note[] notes, MotifSelection selection) = Bars(s_quarterAndEighths, s_quarters, s_quarterAndEighths, s_quarters, s_quarterAndEighths, s_quarterAndEighths, s_quarterAndEighths, s_quarterAndEighths);

        PlaceRhythm rhythm = PlaceRhythm.Of(notes, s_threeFour, selection, Words.Russian);

        Assert.Equal(2, rhythm.Patterns.Count);
        Assert.Equal([1, 3, 5, 6, 7, 8], rhythm.Patterns[0].Bars);
        Assert.Equal("такты 1, 3, 5–8", rhythm.Patterns[0].Label);
        Assert.Equal("♩ ♪ ♪ ♪ ♪", rhythm.Patterns[0].Figure);
        Assert.Equal("четверть–восьмая–восьмая–восьмая–восьмая", rhythm.Patterns[0].Spoken);
        Assert.Equal("такты 2, 4", rhythm.Patterns[1].Label);
        Assert.Equal("♩ ♩ ♩", rhythm.Patterns[1].Figure);
        Assert.Equal(6, rhythm.Patterns[0].Places.Count);
        Assert.Empty(rhythm.Syncopations);
        Assert.False(rhythm.Inferred);
    }

    [Fact]
    public void A_place_where_no_bar_s_rhythm_repeats_has_no_patterns_to_tell()
    {
        (Note[] notes, MotifSelection selection) = Bars(s_quarterAndEighths, s_quarters);

        Assert.Empty(PlaceRhythm.Of(notes, s_threeFour, selection).Patterns);
    }

    [Fact]
    public void A_pattern_that_opens_with_a_rest_says_so_and_one_of_odd_lengths_has_no_signs()
    {
        (Note[] notes, MotifSelection selection) = Bars([480, 960], [480, 960], [0, 200], [0, 200]);

        PlaceRhythm rhythm = PlaceRhythm.Of(notes, s_threeFour, selection, Words.English);

        Assert.Equal("𝄽 ♩ ♩", rhythm.Patterns[0].Figure);
        Assert.Equal("quarter rest–quarter–quarter", rhythm.Patterns[0].Spoken);
        Assert.Equal("bars 1, 2", rhythm.Patterns[0].Label);
        Assert.Null(rhythm.Patterns[1].Figure);
        Assert.Null(rhythm.Patterns[1].Spoken);
        Assert.True(rhythm.Inferred);
    }

    [Fact]
    public void A_note_held_from_off_the_beat_into_the_next_beat_is_a_syncopation_with_its_place()
    {
        Note[] notes = [ImportedNote.Of("a", 60, 0, 240), ImportedNote.Of("b", 62, 240, 480), ImportedNote.Of("c", 64, 720, 240)];
        MotifSelection selection = MotifSelector.Select(notes, s_threeFour, TickSpan.FromBounds(Tick.Zero, new Tick(1440)), SelectionFilter.All);

        (FactPlace place, string spoken) = Assert.Single(PlaceRhythm.Of(notes, s_threeFour, selection, Words.English).Syncopations);

        Assert.Equal(["b"], place.NoteIds);
        Assert.Equal("after 1.1, held into 1.2", place.Label);
        Assert.Equal("bar 1, after beat 1, held into beat 2", spoken);
    }

    [Fact]
    public void A_syncopation_is_written_in_numerals_on_the_screen_and_in_words_for_a_screen_reader()
    {
        // 3/4: an eighth, a quarter from off the beat, and the third beat's quarter held over the bar line.
        Note[] notes = [ImportedNote.Of("a", 60, 0, 240), ImportedNote.Of("b", 62, 240, 480), ImportedNote.Of("c", 64, 960, 960)];
        MotifSelection selection = MotifSelector.Select(notes, s_threeFour, TickSpan.FromBounds(Tick.Zero, new Tick(2880)), SelectionFilter.All);

        (FactPlace Place, string Spoken)[] russian = [.. PlaceRhythm.Of(notes, s_threeFour, selection, Words.Russian).Syncopations];

        Assert.Equal(["после 1.1, до 1.2", "1.3, через тактовую черту"], russian.Select(static held => held.Place.Label));
        Assert.Equal(["такт 1, после доли 1, до доли 2", "такт 1, доля 3, через тактовую черту"], russian.Select(static held => held.Spoken));
    }
}