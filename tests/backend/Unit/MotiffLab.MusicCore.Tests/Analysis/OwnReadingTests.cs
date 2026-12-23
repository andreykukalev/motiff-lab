using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>
/// The musician's own reading of a piece (decision record 0046): their chords, keys and sections, in time order, a new
/// place over an old one making the old one give way at the edge, and what each answers at a tick.
/// </summary>
public class OwnReadingTests
{
    private static readonly DateTimeOffset s_now = new(2026, 12, 23, 9, 0, 0, TimeSpan.Zero);

    private static readonly MusicalKey s_aMinor = new(0, KeyMode.Minor);

    private static readonly MusicalKey s_cMajor = new(0, KeyMode.Major);

    internal static TickSpan Span(long onset, long end) => TickSpan.FromBounds(new Tick(onset), new Tick(end));

    /// <summary>A chord on a white key: "E", "Am".</summary>
    internal static OwnChord Chord(long onset, long end, char root, ChordQuality quality = ChordQuality.Major) =>
        new(Span(onset, end), new SpelledName("CDEFGAB".IndexOf(root), 0), quality, s_now);

    internal static OwnSection Section(long onset, long end, string? name = null) => new(Span(onset, end), name);

    private static (long, long, string)[] Chords(OwnReading own) => [.. own.Chords.Select(static chord => (chord.Span.Onset.Value, chord.Span.End.Value, chord.Symbol))];

    private static (long, long, string?)[] Sections(OwnReading own) => [.. own.Sections.Select(static section => (section.Span.Onset.Value, section.Span.End.Value, section.Name))];

    [Theory]
    [InlineData(2, 0, ChordQuality.Major, "E")]
    [InlineData(5, 0, ChordQuality.Minor, "Am")]
    [InlineData(6, -1, ChordQuality.Minor, "B♭m")]
    [InlineData(3, 1, ChordQuality.Diminished7, "F♯dim7")]
    public void A_chord_is_written_on_the_letter_the_musician_chose(int step, int alter, ChordQuality quality, string symbol)
    {
        var chord = new OwnChord(Span(0, 960), new SpelledName(step, alter), quality, s_now);

        Assert.Equal(symbol, chord.Symbol);
        Assert.Equal(quality, chord.Chord.Quality);
    }

    [Fact]
    public void A_chord_over_older_ones_makes_them_give_way_at_the_edge()
    {
        OwnReading own = OwnReading.None.WithChord(Chord(0, 1000, 'C')).WithChord(Chord(1000, 2000, 'G'));

        Assert.Equal([(0, 600, "C"), (600, 1400, "E"), (1400, 2000, "G")], Chords(own.WithChord(Chord(600, 1400, 'E'))));
        Assert.Equal([(0, 2000, "E")], Chords(own.WithChord(Chord(0, 2000, 'E'))));
        // Laid inside one, it leaves that one on both sides of it.
        Assert.Equal([(0, 200, "C"), (200, 400, "E"), (400, 1000, "C"), (1000, 2000, "G")], Chords(own.WithChord(Chord(200, 400, 'E'))));
        // Taken off a place, only what lies in the place goes.
        Assert.Equal([(0, 600, "C"), (1400, 2000, "G")], Chords(own.WithoutChords(Span(600, 1400))));
        Assert.Equal(OwnReading.None, own.WithoutChords(Span(0, 2000)));
    }

    [Fact]
    public void A_key_holds_from_its_place_until_the_next_one_and_before_the_first_there_is_none()
    {
        var c = new OwnKey(new Tick(1000), s_cMajor);
        var a = new OwnKey(new Tick(3000), s_aMinor);
        OwnReading own = OwnReading.None.WithKey(a).WithKey(c);

        Assert.Equal([c, a], own.Keys);
        Assert.Null(own.KeyAt(new Tick(999)));
        Assert.Equal(c, own.KeyAt(new Tick(2999)));
        Assert.Equal(a, own.KeyAt(new Tick(3000)));
        Assert.Equal([c with { Key = s_aMinor }, a], own.WithKey(c with { Key = s_aMinor }).Keys);
        Assert.Equal([a], own.WithoutKey(c.From).Keys);
        Assert.Equal([new OwnKey(Tick.Zero, s_aMinor)], own.InKey(s_aMinor).Keys);
        Assert.True(own.WithoutKey(null).IsEmpty);
    }

    [Fact]
    public void A_section_may_begin_on_an_upbeat_bear_no_name_or_one_another_bears()
    {
        OwnReading own = OwnReading.None.WithSection(Section(240, 2000, " Тема ")).WithSection(Section(3000, 4000)).WithSection(Section(5000, 6000, "Тема"));

        Assert.Equal([(240, 2000, "Тема"), (3000, 4000, null), (5000, 6000, "Тема")], Sections(own));
        Assert.Null(own.SectionAt(new Tick(239)));
        Assert.Equal("Тема", own.SectionAt(new Tick(240))!.Name);
        Assert.Null(own.SectionAt(new Tick(2000)));
        Assert.Equal([(240, 1500, "Тема"), (1500, 3500, "Середина"), (3500, 4000, null), (5000, 6000, "Тема")], Sections(own.WithSection(Section(1500, 3500, "Середина"))));
        Assert.Equal([(240, 2000, "Тема"), (3000, 4000, null)], Sections(own.WithoutSection(own.Sections[2])));
    }

    [Fact]
    public void Places_from_elsewhere_are_ordered_and_parted_where_they_overlap()
    {
        OwnReading own = OwnReading.Of(
            [Chord(1000, 2000, 'G'), Chord(0, 1200, 'C'), Chord(200, 300, 'E')],
            [new(new Tick(960), s_cMajor), new(Tick.Zero, s_aMinor), new(new Tick(960), s_aMinor)],
            []);

        Assert.Equal([(0, 1200, "C"), (1200, 2000, "G")], Chords(own));
        Assert.Equal([new OwnKey(Tick.Zero, s_aMinor), new OwnKey(new Tick(960), s_aMinor)], own.Keys);
        Assert.Equal(own, OwnReading.Of(own.Chords, own.Keys, own.Sections));
    }
}
