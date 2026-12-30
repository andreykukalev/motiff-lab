using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// A piece marked up in 1.27, whose bars 2 and 4 are printed longer than 4/4 (six and ten quarters), so that build counted
/// them as two and three: it opens with the printed bars, and all the musician's work stands on the same music (decision
/// record 0047). The file was written by the music-core of the tag v1.27.
/// </summary>
public class LongBarsFormatTests
{
    private const string Golden = "v26-long-bars.motiff.json";

    /// <summary>Where the printed bars begin, and the end: 4, 6, 4, 10, 4 and 4 quarters.</summary>
    private static readonly long[] s_starts = [0, 1920, 4800, 6720, 11520, 13440, 15360];

    private static Project Opened() => ProjectFile.Read(GoldenFiles.Kept(Golden));

    [Fact]
    public void A_bar_printed_longer_than_its_signature_is_one_bar_with_one_number()
    {
        ImportedPiece piece = OpenedProject.Open(Opened()).Piece;

        Bar[] bars = [.. piece.Meter.BarsBefore(piece.End)];
        Assert.Equal([1, 2, 3, 4, 5, 6], bars.Select(static bar => bar.Number));
        Assert.Equal(s_starts, bars.Select(static bar => bar.Span.Onset.Value).Append(piece.End.Value));
        Assert.All(bars, static bar => Assert.Equal(TimeSignature.CommonTime, bar.Signature));
        Assert.Equal("4:10", piece.Meter.ToPosition(new Tick(11519 / 480 * 480)).ToString());
    }

    [Fact]
    public void Phrases_marks_and_bookmarks_stay_on_their_music()
    {
        JsonObject before = JsonNode.Parse(GoldenFiles.Kept(Golden))!.AsObject();
        JsonObject after = JsonNode.Parse(ProjectFile.Write(Opened()))!.AsObject();

        Assert.True(JsonNode.DeepEquals(GoldenFiles.WithSpans(before["workspace"]!["phrases"]!), after["workspace"]!["phrases"]), "phrases");
        foreach (string field in new[] { "bookmarks", "labels" })
        {
            Assert.True(JsonNode.DeepEquals(before["workspace"]![field], after["workspace"]![field]), field);
        }

        foreach (string field in new[] { "notes", "highlights", "fingering" })
        {
            Assert.True(JsonNode.DeepEquals(before["workspace"]!["marks"]![field], after["workspace"]!["marks"]![field]), field);
        }
    }

    [Fact]
    public void A_stroke_on_a_part_of_a_bar_stands_at_its_moment_of_the_whole_bar()
    {
        Dictionary<string, InkStroke> strokes = Opened().Marks.Ink.ToDictionary(static stroke => stroke.Id);

        // The tick each stroke was written at in 1.27, in the bar as that build counted it.
        Assert.Equal(960, Moment(strokes["m1"]));
        Assert.Equal(1920 + 960, Moment(strokes["m2"]));
        Assert.Equal(3840 + 480, Moment(strokes["m3"]));
        Assert.Equal(6720 + 480, Moment(strokes["m5"]));
        Assert.Equal(8640, Moment(strokes["m6"]));
        Assert.Equal(10560 + 480, Moment(strokes["m7"]));
        Assert.Equal(11520 + 960, Moment(strokes["m8"]));
        // Each is kept against a bar the page draws: against another it would not be drawn at all.
        Assert.All(strokes.Values, static stroke => Assert.Contains(stroke.Bar.Value, s_starts));
        // In the margin: as far from the edge of the line, half of a bar two quarters long.
        Assert.Equal((1920L, -1.0 / 6, StrokeMargin.Left), (strokes["mL"].Bar.Value, strokes["mL"].U, strokes["mL"].Margin!.Value));
        Assert.Equal((6720L, 1.1, StrokeMargin.Right), (strokes["mR"].Bar.Value, Math.Round(strokes["mR"].U, 9), strokes["mR"].Margin!.Value));

        static double Moment(InkStroke stroke)
        {
            int bar = Array.IndexOf(s_starts, stroke.Bar.Value);
            return Math.Round(stroke.Bar.Value + (stroke.U * (s_starts[bar + 1] - stroke.Bar.Value)), 6);
        }
    }

    [Fact]
    public void What_the_file_names_by_a_bars_number_takes_the_printed_one()
    {
        Project project = Opened();

        // Confirmed were the beginnings of bars 2 and 5, and a part of bar 4 that no check spoke of.
        Assert.Equal([2, 5], project.Scan!.ConfirmedBars);
        Assert.Equal([(ReadingMarkKind.Triplets, 2, 3), (ReadingMarkKind.Clef, 4, 4)], project.Scan.Marks.Select(static mark => (mark.Kind, mark.Bar, mark.Last)));
        // Two flags of one reason on the parts of bar 4 are one, not settled while one was not.
        Assert.Equal(["2 BarTooLong True", "4 BarTooLong False", "4 EnginesDisagree False", "6 GraceNotes False"], project.Check!.Select(static flag => $"{flag.Bar} {flag.Reason} {flag.Resolved}"));
        Assert.Equal([2, 5], project.Performances[0].Dismissed);
        Assert.Equal([(4, 2), (6, 1)], project.Performances[0].Taken.Select(static taken => (taken.Bar, taken.Added.Count)));
        Assert.Equal([4, 6], project.Performances[0].Merge!.Decisions.Select(static decision => decision.Bar));
        Assert.Equal((3, 5), project.Drafts[0].Places[0].BaseVariant.From.Bars);
    }

    [Fact]
    public void Saved_in_this_version_it_is_read_back_as_it_is()
    {
        byte[] written = ProjectFile.Write(Opened());

        Assert.Equal(GoldenFiles.Text(written), GoldenFiles.Text(ProjectFile.Write(ProjectFile.Read(written))));
    }

    /// <summary>What the iPad kept by the numbers of then, a conversation with the assistant, finds its bars by the parts they were.</summary>
    [Fact]
    public void The_earlier_numbers_tell_the_printed_bar_and_its_beats()
    {
        var facade = new MusicCoreFacade();
        int piece = JsonNode.Parse(facade.Open("song.motiff.json", GoldenFiles.Kept(Golden), """{"language":"en"}"""))!["piece"]!.GetValue<int>();

        JsonNode earlier = JsonNode.Parse(facade.Call(piece, "bars.earlier", "{}"))!;

        Assert.Equal(1, earlier["first"]!.GetValue<int>());
        Assert.Equal(["1 1-4", "2 1-4", "2 5-6", "3 1-4", "4 1-4", "4 5-8", "4 9-10", "5 1-4", "6 1-4"], earlier["bars"]!.AsArray().Select(static bar => $"{bar!["bar"]} {bar["from"]}-{bar["to"]}"));

        int other = JsonNode.Parse(facade.Open("simple.motiff.json", GoldenFiles.Kept("v26-frame.motiff.json"), """{"language":"en"}"""))!["piece"]!.GetValue<int>();
        Assert.Empty(JsonNode.Parse(facade.Call(other, "bars.earlier", "{}"))!["bars"]!.AsArray());
    }

    [Fact]
    public void The_app_shows_the_printed_numbers_everywhere()
    {
        var facade = new MusicCoreFacade();
        int piece = JsonNode.Parse(facade.Open("song.motiff.json", GoldenFiles.Kept(Golden), """{"language":"en"}"""))!["piece"]!.GetValue<int>();

        JsonNode marks = JsonNode.Parse(facade.Call(piece, "marks", "{}"))!;
        Assert.Equal([1, 2, 2, 4, 4, 4, 5, 2, 4], marks["ink"]!.AsArray().Select(static stroke => stroke!["barNumber"]!.GetValue<int>()));
        string mei = JsonNode.Parse(facade.Call(piece, "notation", "{}"))!["mei"]!.GetValue<string>();
        Assert.Contains("n=\"6\"", mei, StringComparison.Ordinal);
        Assert.DoesNotContain("n=\"7\"", mei, StringComparison.Ordinal);

        // The assistant may name a beat past the meter's four in a bar that has it.
        JsonNode bars = JsonNode.Parse(facade.Call(piece, "assistant.context", "{}"))!["context"]!["bars"]!;
        Assert.Equal(6, bars["to"]!.GetValue<int>());
        Assert.Equal([(1, 4), (2, 6), (3, 4), (4, 10), (5, 4)], bars["beats"]!.AsArray().Select(static meter => (meter!["fromBar"]!.GetValue<int>(), meter["beats"]!.GetValue<int>())));
    }
}