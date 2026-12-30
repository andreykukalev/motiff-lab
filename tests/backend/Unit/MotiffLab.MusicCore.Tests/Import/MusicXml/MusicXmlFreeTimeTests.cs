using System.Text;

using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Import.MusicXml;

/// <summary>Where a score's meter is not known (instruction of 30 December, part 10): nothing is counted there.</summary>
public class MusicXmlFreeTimeTests
{
    private const string FourFour = "<attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time></attributes>";
    private const string Free = "<attributes><divisions>1</divisions><time><senza-misura/></time></attributes>";

    private static string Note(int quarters) => $"<note><pitch><step>C</step><octave>4</octave></pitch><duration>{quarters}</duration></note>";

    /// <summary>The free stretches of a score of these parts; each string is the content of one measure.</summary>
    private static IReadOnlyList<TickSpan> FreeTime(params string[][] parts)
    {
        string list = string.Concat(parts.Select(static (_, index) => $"<score-part id=\"P{index}\"><part-name>Piano</part-name></score-part>"));
        string music = string.Concat(parts.Select(static (measures, index) =>
            $"<part id=\"P{index}\">{string.Concat(measures.Select(static (measure, at) => $"<measure number=\"{at + 1}\">{measure}</measure>"))}</part>"));
        return MusicXmlImporter.Import(Encoding.UTF8.GetBytes($"<score-partwise><part-list>{list}</part-list>{music}</score-partwise>")).FreeTime;
    }

    [Fact]
    public void Free_time_lasts_to_the_next_signature_written_though_it_repeats_the_one_before()
    {
        Assert.Equal([TickSpan.FromBounds(new Tick(1920), new Tick(6240))], FreeTime([FourFour + Note(4), Free + Note(9), FourFour + Note(4)]));
        Assert.Equal([TickSpan.FromBounds(new Tick(1920), new Tick(6240))], FreeTime([FourFour + Note(4), Free + Note(9)]));
        Assert.Empty(FreeTime([FourFour + Note(4)]));
    }

    [Fact]
    public void Before_the_first_signature_written_the_meter_is_not_known()
    {
        Assert.Equal([TickSpan.FromBounds(Tick.Zero, new Tick(3840))], FreeTime(["<attributes><divisions>1</divisions></attributes>" + Note(4), Note(4)]));
        Assert.Equal([TickSpan.FromBounds(Tick.Zero, new Tick(4320))], FreeTime([Free + Note(9), FourFour + Note(4)]));
    }

    /// <summary>3/8 + 2/4 is no signature the app reads: the bars are not counted by the one before.</summary>
    [Theory]
    [InlineData("<beats>3</beats><beat-type>8</beat-type><beats>2</beats><beat-type>4</beat-type>")]
    [InlineData("<beats>3</beats><beat-type>5</beat-type>")]
    public void From_a_signature_that_is_not_read_the_meter_is_not_known(string time)
    {
        string unread = $"<attributes><time>{time}</time></attributes>";
        Assert.Equal([TickSpan.FromBounds(new Tick(1920), new Tick(3840))], FreeTime([FourFour + Note(4), unread + Note(4), FourFour + Note(4)]));
    }

    [Fact]
    public void A_signature_of_another_part_at_the_same_place_counts_for_both()
    {
        Assert.Empty(FreeTime([Free + Note(4)], [FourFour + Note(4)]));
        Assert.Equal([TickSpan.FromBounds(new Tick(1920), new Tick(3840))], FreeTime([FourFour + Note(4), Free + Note(4)], [FourFour + Note(4), Free + Note(4)]));
    }
}