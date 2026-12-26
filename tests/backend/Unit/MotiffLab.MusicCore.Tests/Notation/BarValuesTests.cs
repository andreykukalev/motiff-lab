using System.Text;
using System.Xml.Linq;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Notation;

/// <summary>The note values a span of a bar is written in (<see cref="BarValues"/>).</summary>
public class BarValuesTests
{
    private static ValueGrid Grid(TimeSignature signature, long origin = 0) => new(origin, FeltPulse.Ticks(signature), BarValues.Middle(signature));

    private static (long Start, int Dur, int Dots)[] Values(long from, long to, ValueGrid grid) =>
        [.. BarValues.Decompose(from, to, grid).Select(value => (value.Start, value.Dur, value.Dots))];

    [Theory]
    [InlineData(6, 8, true, 720, 0)]
    [InlineData(12, 8, true, 720, 1440)]
    [InlineData(9, 8, true, 720, 0)]
    [InlineData(3, 8, false, 240, 0)]
    [InlineData(4, 4, false, 480, 960)]
    [InlineData(3, 4, false, 480, 0)]
    [InlineData(2, 2, false, 960, 0)]
    public void Compound_meters_pulse_in_dotted_beats_and_bars_of_four_have_a_middle(int numerator, int denominator, bool compound, long pulse, long middle)
    {
        var signature = new TimeSignature(numerator, denominator);

        Assert.Equal((compound, pulse, middle), (FeltPulse.IsCompound(signature), FeltPulse.Ticks(signature), BarValues.Middle(signature)));
    }

    [Fact]
    public void A_value_starts_on_a_multiple_of_its_length_or_the_beat_and_crosses_the_middle_only_from_the_bar_start()
    {
        ValueGrid common = Grid(TimeSignature.CommonTime);

        Assert.Equal([(0L, 1, 0)], Values(0, 1920, common));
        Assert.Equal([(0L, 2, 1)], Values(0, 1440, common));
        Assert.Equal([(480L, 4, 0), (960L, 2, 0)], Values(480, 1920, common));
        Assert.Equal([(240L, 8, 0), (480L, 4, 0)], Values(240, 960, common));
    }

    [Fact]
    public void A_compound_bar_is_written_in_dotted_values()
    {
        ValueGrid sixEight = Grid(new TimeSignature(6, 8));

        Assert.Equal([(0L, 2, 1)], Values(0, 1440, sixEight));
        Assert.Equal([(720L, 4, 1)], Values(720, 1440, sixEight));
    }

    [Fact]
    public void Notes_heard_take_a_common_syncopation_as_one_value()
    {
        // v1.8 з-3а: with the beat given (notes heard, written for reading).
        ValueGrid common = Grid(TimeSignature.CommonTime);
        ValueGrid heard = common with { Beat = 480 };

        Assert.Equal([(240L, 4, 0)], Values(240, 720, heard));
        Assert.Equal([(240L, 4, 1)], Values(240, 960, heard));
        Assert.Equal([(120L, 8, 0)], Values(120, 360, heard));
        Assert.Equal([(120L, 8, 1)], Values(120, 480, heard));
        Assert.Equal([(240L, 8, 0), (480L, 8, 0)], Values(240, 720, common));
        Assert.Equal([(240L, 8, 0), (480L, 4, 0)], Values(240, 960, common));

        // The middle of a 4/4 bar stays visible.
        Assert.Equal([(720L, 8, 0), (960L, 8, 0)], Values(720, 1200, heard));
    }

    [Fact]
    public void In_a_compound_bar_notes_heard_take_only_the_8th_quarter_inside_the_pulse()
    {
        ValueGrid sixEight = Grid(new TimeSignature(6, 8));
        ValueGrid heard = sixEight with { Beat = 240 };

        Assert.Equal([(240L, 4, 0)], Values(240, 720, heard));
        Assert.Equal([(960L, 4, 0)], Values(960, 1440, heard));
        Assert.Equal([(240L, 8, 0), (480L, 8, 0)], Values(240, 720, sixEight));
    }

    [Fact]
    public void A_rest_is_never_syncopated()
    {
        ValueGrid heard = Grid(TimeSignature.CommonTime) with { Beat = 480 };

        Assert.Equal([8, 8], BarValues.Fill(240, 720, heard, space: false).Cast<Rest>().Select(rest => rest.Dur));
        Assert.Equal([8, 8], BarValues.Fill(240, 720, heard, space: false, []).Cast<Rest>().Select(rest => rest.Dur));
    }

    [Fact]
    public void A_pickup_counts_from_where_a_full_bar_would_start()
    {
        Assert.Equal([(1440L, 4, 0)], Values(1440, 1920, Grid(TimeSignature.CommonTime)));
        Assert.Equal([(0L, 4, 0)], Values(0, 480, Grid(TimeSignature.CommonTime, origin: -1440)));
    }

    [Fact]
    public void In_a_triplet_beat_three_values_take_the_time_of_two()
    {
        TupletSpan triplet = new(480, 480, 3, 2);

        (long Start, long Ticks, int Dur, TupletSpan? Tuplet)[] Pieces(long to) => [.. BarValues.Pieces(0, to, Grid(TimeSignature.CommonTime), [triplet])
            .Select(piece => (piece.Start, piece.Ticks, piece.Dur, piece.Tuplet))];

        Assert.Equal([(0L, 480L, 4, null), (480L, 160L, 8, triplet)], Pieces(640));
        Assert.Equal([(0L, 480L, 4, null), (480L, 320L, 4, triplet)], Pieces(800));
    }

    [Fact]
    public void A_rest_fills_the_time_and_a_lower_voice_fills_it_with_spaces()
    {
        Rest rest = Assert.IsType<Rest>(Assert.Single(BarValues.Fill(0, 480, Grid(TimeSignature.CommonTime), space: false)));
        Rest space = Assert.IsType<Rest>(Assert.Single(BarValues.Fill(0, 480, Grid(TimeSignature.CommonTime), space: true, [])));

        Assert.Equal((4, false, true), (rest.Dur, rest.IsSpace, space.IsSpace));
    }

    [Fact]
    public void A_span_off_the_grid_is_written_whole()
    {
        ValueGrid common = Grid(TimeSignature.CommonTime);

        // A bar of 1280 ticks: from the last 32nd before its end, and from a third of a beat.
        Assert.Equal([(1260L, 128, 0)], Values(1260, 1280, common));
        Assert.Equal([(1261L, 128, 0)], Values(1261, 1266, common));
        Assert.Equal([(1200L, 32, 0)], Values(1200, 1280, common));
        Assert.Equal(1280 - 160, BarValues.Decompose(160, 1280, common).Sum(static value => value.Ticks));
    }

    /// <summary>Bars that begin or end off the grid of 32nds, as "step length" by bar, and what is written of them (#1384).</summary>
    [Theory]
    // A bar read too short for its meter, in the middle of a piece: the next one stands on its own beats.
    [InlineData("C1920|C160 C160 C160 C160 C160 C160 C160 C160|D480 E480 F480 G480", "c1|c8 c8 c8 c8 c8 c8 c16 c32 c32 c32|d4 e4 f4 g4")]
    // The piece ends where its last bar does: no empty bar comes after it.
    [InlineData("C1920|C160 C160 C160 C160 C160 C160 C160|D480 E480 F480 G480|C1920", "c1|c8 c8 c8 c8 c8 c8 c16|d4 e4 f4 g4|c1")]
    // The last note of such a bar ends at its line.
    [InlineData("C1920|C160 C160 C160 C160 E120 E120 E120 F60 A60|D480 E480 F480 G480", null)]
    // A pickup of a length off the grid keeps its note, at its start.
    [InlineData("C30|D480 E480 F480 G480|C1920", "c64|d4 e4 f4 g4|c1")]
    [InlineData("C90|D480 E480 F480 G480|C1920", null)]
    [InlineData("C160|D480 E480 F480 G480|C1920", null)]
    public void Bars_off_the_grid_keep_their_notes(string piece, string? written)
    {
        string[][] bars = [.. piece.Split('|').Select(static bar => bar.Split(' '))];
        string xml = $"""
            <score-partwise><part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list><part id="P1">
            {string.Concat(bars.Select(static (bar, index) => $"<measure number=\"{index + 1}\">{(index > 0 ? "" : "<attributes><divisions>480</divisions><time><beats>4</beats><beat-type>4</beat-type></time></attributes>")}{string.Concat(bar.Select(static note => $"<note><pitch><step>{note[0]}</step><octave>5</octave></pitch><duration>{note[1..]}</duration><voice>1</voice></note>"))}</measure>"))}
            </part></score-partwise>
            """;
        MusicXmlImport import = MusicXmlImporter.Import(Encoding.UTF8.GetBytes(xml));

        XElement mei = XDocument.Parse(NotationGenerator.Generate(import.Notes, import.Meter, [], import.End, "").Mei).Root!;

        static IEnumerable<XElement> Named(XElement within, string name) => within.Descendants().Where(element => element.Name.LocalName == name);
        XElement[] measures = [.. Named(mei, "measure")];
        // Each note begins in its own bar, once, and what is tied over is ended.
        Assert.Equal(bars.Select(static bar => string.Concat(bar.Select(static note => char.ToLowerInvariant(note[0])))),
            measures.Select(measure => string.Concat(Named(measure, "note").Where(static note => (string?)note.Attribute("tie") is null or "i").Select(static note => (string?)note.Attribute("pname")))));
        Assert.All(measures, measure => Assert.Equal(Named(measure, "note").Count(static note => (string?)note.Attribute("tie") == "i"), Named(measure, "note").Count(static note => (string?)note.Attribute("tie") == "t")));
        if (written is not null)
        {
            Assert.Equal(written, string.Join('|', measures.Select(measure => string.Join(' ', Named(measure, "note").Select(static note => (string?)note.Attribute("pname") + (string?)note.Attribute("dur"))))));
        }
    }
}