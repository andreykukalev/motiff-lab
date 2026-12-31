using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Analysis;

/// <summary>The app's version of the piece's sections, and that it has none where the notes ground none (canvas VP-10, VP-17).</summary>
public class SectionGuessTests
{
    private const long Quarter = 480;

    /// <summary>Four bars of the piece's beginning, eight notes and more so that a return can be told.</summary>
    private static readonly int[][] s_opening = [[60, 62, 64, 65], [67, 65, 64, 62], [60, 64, 67, 72], [71, 67, 65, 62]];

    /// <summary>Quarter notes in 4/4, one array per bar.</summary>
    private static Note[] Piece(params int[][] bars) =>
        [.. bars.SelectMany((pitches, bar) => pitches.Select((pitch, beat) => ImportedNote.Of($"n{bar + 1}.{beat + 1}", pitch, ((bar * 4) + beat) * Quarter, Quarter)))];

    /// <summary>Bars of one figure each, all different, heard nowhere else.</summary>
    private static int[][] Other(int bars, int from) => [.. Enumerable.Range(0, bars).Select(bar => new[] { from + bar, from + 7, from + bar, from + 3 })];

    private static string[] Read(Note[] notes) =>
        [.. SectionGuess.Of(notes, MeterMap.Default, notes[^1].Span.End).Select(static section => $"{section.Letter} {MeterMap.Default.BarAt(section.Span.Onset).Number}–{OwnPlaces.LastBar(MeterMap.Default, section.Span)}")];

    [Fact]
    public void Fur_Elise_is_five_sections_as_on_the_canvas()
    {
        ImportedPiece piece = PieceImporter.Import("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"))).Piece!;

        IReadOnlyList<GuessedSection> sections = SectionGuess.Of(piece.Notes, piece.Meter, piece.End);

        Assert.Equal(
            ["A 0.3–23", "B 24–39.2", "A 39.3–60", "C 61–83", "A 84–105"],
            sections.Select(section => $"{section.Letter} {BarText.OnScreen(Words.Russian, piece.Meter).Span(BarSpan.Of(piece.Meter, piece.End, section.Span))}"));
        Assert.Equal([2, 0, 2, 0, 0], sections.Select(static section => section.Pickup));
        Assert.Equal([null, null, null, "A2", null], sections.Select(static section => section.Bass?.ToString()));
    }

    [Fact]
    public void Music_heard_once_between_two_returns_of_the_beginning_is_a_section()
    {
        Assert.Equal(["A 1–4", "B 5–12", "A 13–16"], Read(Piece([.. s_opening, .. Other(8, 40), .. s_opening])));
        Assert.Equal(["A 1–4", "B 5–12", "A 13–16", "C 17–25"], Read(Piece([.. s_opening, .. Other(8, 40), .. s_opening, .. Other(9, 80)])));
    }

    [Fact]
    public void A_part_heard_with_the_beginning_each_time_belongs_to_its_section()
    {
        int[][] opening = [.. s_opening, .. Other(9, 90)];

        Assert.Equal(["A 1–13", "B 14–21", "A 22–34"], Read(Piece([.. opening, .. Other(8, 40), .. opening])));
    }

    [Fact]
    public void Without_a_return_or_without_long_music_beside_it_there_is_no_version()
    {
        Assert.Empty(Read(Piece([.. s_opening, .. Other(20, 40)])));
        Assert.Empty(Read(Piece([.. s_opening, .. Other(7, 40), .. s_opening])));
        Assert.Empty(Read(Piece([.. s_opening, .. s_opening])));
        // Moved to another pitch is no return: the grounds say «на той же высоте».
        Assert.Empty(Read(Piece([.. s_opening, .. Other(8, 40), .. s_opening.Select(static bar => bar.Select(static pitch => pitch + 5).ToArray())])));
        Assert.Empty(SectionGuess.Of([], MeterMap.Default, Tick.Zero));
    }
}