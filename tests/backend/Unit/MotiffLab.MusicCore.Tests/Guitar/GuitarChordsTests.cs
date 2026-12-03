using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Guitar.GuitarFixtures;

namespace MotiffLab.MusicCore.Tests.Guitar;

/// <summary>The chords of a guitar version on notes written here: the capo search, the seventh carried by a neighbour note, the shapes, and an accompaniment's broken chords.</summary>
public class GuitarChordsTests
{
    /// <summary>B, F♯, G♯m, E: hard shapes as written, G, D, Em, C under a capo on the 4th fret.</summary>
    private static readonly Note[] s_inB = [.. Bars(
        ([47, 51, 54], [71, 66, 63, 66]),
        ([42, 46, 49], [70, 66, 61, 66]),
        ([44, 47, 51], [68, 63, 59, 63]),
        ([40, 44, 47], [68, 64, 59, 64]))];

    private static readonly MusicalKey s_bMajor = MusicalKey.OnTonic(11, KeyMode.Major);

    /// <summary>A bar of C, F and G each, the right hand breaking the chord in leaps over the left hand's root.</summary>
    private static (int[], int[])[] BrokenChords(int bars) => [.. new (int[], int[])[]
    {
        ([48], [60, 67, 76, 67, 72, 67, 76, 67]),
        ([41], [65, 72, 81, 72, 77, 72, 81, 72]),
        ([43], [67, 74, 83, 74, 79, 74, 83, 74]),
    }.Take(bars)];

    [Fact]
    public void At_melody_and_chords_the_capo_is_where_most_chords_are_easy_open_shapes()
    {
        GuitarVersion version = GuitarVersion.Of(s_inB, MeterMap.Default, s_bMajor, new GuitarRequest(GuitarLevel.MelodyAndChords, null, FingeringStrategy.Comfortable));

        Assert.Equal(4, version.Chords.Count);
        Assert.True(version.Capo > 0);
        int without = version.Chords.Count(chord => ChordShapes.Of(chord.Chord).IsEasy);
        Assert.True(version.Chords.Count(chord => chord.Shape.IsEasy) > without);
        Assert.Equal(["B", "F♯", "G♯m", "E"], version.Chords.Select(chord => chord.Chord.Symbol(s_bMajor)));
        Assert.Contains(version.Facts(MeterMap.Default, Words.English), fact => fact.Id == "guitar.capo" && fact.Text.StartsWith($"Capo on fret {version.Capo}:", StringComparison.Ordinal));
    }

    [Fact]
    public void Without_chords_the_capo_is_none_unless_asked_for()
    {
        GuitarVersion melody = GuitarVersion.Of(s_inB, MeterMap.Default, s_bMajor, GuitarRequest.Melody);

        Assert.Equal(0, melody.Capo);
        Assert.Empty(melody.Chords);
        Assert.DoesNotContain(melody.Facts(MeterMap.Default, Words.English), fact => fact.Id == "guitar.capo");
    }

    [Fact]
    public void A_seventh_only_a_neighbour_note_carries_is_left_out_of_the_chord()
    {
        var emaj7 = new ChordSpan(new TickSpan(Tick.Zero, Whole), new ChordLabel(4, ChordQuality.Major7), new Pitch(40), 70, [], []);
        Note[] chord = [N("e", 52, 0, Whole, Hand.Left), N("g", 56, 0, Whole, Hand.Left), N("b", 59, 0, Whole, Hand.Left)];
        Note[] neighbour = [.. chord, N("m1", 76, 0, 240, Hand.Right), N("m2", 75, 240, 240, Hand.Right), N("m3", 76, 480, 3 * 480, Hand.Right)];
        Note[] held = [.. chord, N("m1", 76, 0, 480, Hand.Right), N("m2", 75, 480, 1440, Hand.Right)];

        Assert.Equal(new ChordLabel(4, ChordQuality.Major), GuitarChords.Named(emaj7, neighbour));
        Assert.Equal(emaj7.Chord, GuitarChords.Named(emaj7, held));
    }

    [Fact]
    public void A_diagram_starts_at_the_nut_while_the_fingers_are_within_four_frets_else_at_the_lowest()
    {
        Assert.Equal(1, new ChordShape([null, 0, 2, 2, 1, 0], IsOpen: true, IsEasy: true).BaseFret);
        Assert.Equal(1, new ChordShape([null, 2, 4, 4, 3, 2], IsOpen: true, IsEasy: false).BaseFret);
        Assert.Equal(5, new ChordShape([null, 5, 8, 7, 7, null], IsOpen: false, IsEasy: false).BaseFret);
        Assert.Equal(1, new ChordShape([null, null, null, null, null, null], IsOpen: false, IsEasy: false).BaseFret);
    }

    [Fact]
    public void Every_shape_sounds_only_the_chords_tones_with_its_root_and_third()
    {
        int[] strings = [.. GuitarInstrument.Standard.Strings.Reverse()];
        foreach (ChordQuality quality in Enum.GetValues<ChordQuality>())
        {
            for (int root = 0; root < 12; root++)
            {
                var label = new ChordLabel(root, quality);
                ChordShape shape = ChordShapes.Of(label);
                int[] sounding = [.. shape.Frets.Select((fret, at) => fret is { } held ? (strings[at] + held) % 12 : -1).Where(pitchClass => pitchClass >= 0)];

                Assert.Equal(6, shape.Frets.Count);
                Assert.All(sounding, pitchClass => Assert.True(label.Contains(pitchClass), $"{label} sounds {pitchClass}"));
                Assert.Contains(label.PitchClasses[0], sounding);
                Assert.Contains(label.PitchClasses[1], sounding);
            }
        }
    }

    [Fact]
    public void Three_bars_in_a_row_of_a_broken_chord_in_the_top_voice_are_said_and_less_sure()
    {
        Note[] notes = [.. Bars(BrokenChords(3))];
        GuitarVersion version = GuitarVersion.Of(notes, MeterMap.Default, MusicalKey.CMajor, GuitarRequest.Melody);
        int first = MeterMap.Default.BarAt(Tick.Zero).Number;

        Assert.Equal([first, first + 1, first + 2], version.Counts.ArpeggioBars);
        Assert.All(version.Melody.Notes, note => Assert.Equal(GuitarVersion.ArpeggioConfidence, note.Note.Attribution.Confidence));
        GuitarFact fact = Assert.Single(version.Facts(MeterMap.Default, Words.English), fact => fact.Id == "guitar.arpeggio");
        Assert.Equal(24, fact.Places[0].NoteIds.Count);
    }

    [Fact]
    public void A_melody_that_breaks_its_chord_for_two_bars_is_still_the_melody()
    {
        GuitarVersion version = GuitarVersion.Of([.. Bars(BrokenChords(2))], MeterMap.Default, MusicalKey.CMajor, GuitarRequest.Melody);

        Assert.Empty(version.Counts.ArpeggioBars);
        Assert.All(version.Melody.Notes, note => Assert.Equal(MotifTexture.Confidence, note.Note.Attribution.Confidence));
    }
}