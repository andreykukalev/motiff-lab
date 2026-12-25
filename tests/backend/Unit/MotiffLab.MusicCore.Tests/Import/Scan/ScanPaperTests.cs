using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Pieces;

using static MotiffLab.MusicCore.Tests.Import.Scan.ScanRepairTests;

namespace MotiffLab.MusicCore.Tests.Import.Scan;

/// <summary>The lines of a scanned page (decision record 0047): those its engine marked, or, when it marked none, the systems its bars were found in.</summary>
public class ScanPaperTests
{
    /// <summary>Four bars of 4/4 whose right hand tells them apart; <paramref name="marked"/> are the bars, from 0, the engine says begin a line.</summary>
    private static byte[] Reading(params int[] marked)
    {
        string[] steps = ["C", "D", "E", "F"];
        return Score(2, "4", [.. steps.Select((step, bar) => (marked.Contains(bar) ? "<print new-system=\"yes\"/>" : "")
            + string.Concat(Enumerable.Repeat(Note(step, 5, 2, 1), 4)) + Backup(8) + Note("C", 3, 8, 2))]);
    }

    /// <summary>A page 1000 pixels wide with systems of the bars given, each bar 200 wide, a staff's lines 8 apart.</summary>
    private static ScanEvidence Evidence(params int[] systems) => ScanEvidence.Parse(JsonSerializer.Serialize(new
    {
        evidence = 1,
        image = new { width = 1000, height = 1400, rotated = 0 },
        systems = systems.Select(static (bars, system) => new
        {
            box = new[] { 100.0, 100 + (system * 200), 900, 220 + (system * 200) },
            staves = new[] { new { staff = 1, space = 8.0 }, new { staff = 2, space = 8.0 } },
            bars = Enumerable.Range(0, bars).Select(static bar => new { x = new[] { 100 + (bar * 200.0), 300 + (bar * 200.0) } }),
        }),
        symbols = Array.Empty<object>(),
    }));

    private static ScorePrints Prints(byte[] score, ScanEvidence? evidence) => ScorePrints.Of(ScanMerge.Merge([new ScanReading("homr", score)], evidence).MusicXml);

    [Fact]
    public void The_systems_the_bars_were_found_in_are_the_lines_of_a_reading_that_marks_none()
    {
        ScorePrints prints = Prints(Reading(), Evidence(3, 1));

        Assert.Equal([0, 3], prints.Lines);
        // A staff of 32 of the 1000 pixels of paper taken to be A4, a line of 600.
        Assert.Equal(new NoteSize(6.72m, 126), prints.Size);
    }

    [Fact]
    public void The_lines_an_engine_marked_stand() =>
        Assert.Equal([2], Prints(Reading(2), Evidence(3, 1)).Lines);

    [Fact]
    public void A_page_with_no_evidence_does_not_tell_its_lines()
    {
        Assert.Empty(Prints(Reading(), null).Lines);
        Assert.Null(Prints(Reading(), null).Size);
    }
}
