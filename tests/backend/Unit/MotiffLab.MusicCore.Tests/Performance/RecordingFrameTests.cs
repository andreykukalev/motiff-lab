using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Performance;

/// <summary>
/// The frame of a recording's notes from the piece's Notes (decision record 0037), on the reference recording of Amazing
/// Grace (3/4, a quarter pickup, in G; <c>Import/Transcription/Fixtures/README.md</c>); its measures are in the ratchet
/// (<c>RecordingMeasureTests</c>, line "a1").
/// </summary>
public class RecordingFrameTests
{
    private static string Fixture(params string[] parts) => Path.Combine([AppContext.BaseDirectory, "Import", .. parts]);

    private static ImportedPiece Heard() =>
        PieceImporter.Import("heard.mid", File.ReadAllBytes(Fixture("Transcription", "Fixtures", "transkun-amazing-grace-played.mid"))).Piece!;

    private static ImportedPiece Notes(params string[] path) => PieceImporter.Import(path[^1], File.ReadAllBytes(Fixture(path))).Piece!;

    private static ImportedPiece Grace() => Notes("Transcription", "Fixtures", "amazing-grace.musicxml");

    [Fact]
    public void The_bars_their_numbers_pickup_and_key_come_from_the_Notes_and_say_so()
    {
        ImportedPiece heard = Heard();

        (FrameFound found, ImportedPiece written) = RecordingFrame.Heard(heard, Grace(), "Amazing Grace (MusicXML)");

        GridReference reference = found.Grid!.Reference!;
        Assert.True(found.MatchedPercent >= 90, $"{found.MatchedPercent} %");
        Assert.Equal(0, found.Transposed);
        Assert.Equal([0, .. Enumerable.Range(1, 16)], reference.Numbers.Take(17).Select(number => number.Printed ?? -1));
        Assert.True(written.Meter.HasPickup);
        Assert.Equal(new TimeSignature(3, 4), written.Meter.BarAt(new Tick(written.Meter.PickupDuration)).Signature);
        Assert.Equal(1, Assert.Single(written.Keys).Fifths);
        Assert.Equal(reference.Anchors.Count, reference.Anchors.Distinct().Count());
        Assert.Contains("выведены из нот «Amazing Grace (MusicXML)»", written.Report.Issues.Single(issue => issue.Code == BarGrid.IssueCode).RussianMessage, StringComparison.Ordinal);
        Assert.Equal(heard.Notes.Select(note => (note.Id, note.Pitch)), written.Notes.Select(note => (note.Id, note.Pitch)));
        Assert.Equal(found, RecordingFrame.Find(heard, Grace(), "Amazing Grace (MusicXML)"));
    }

    [Fact]
    public void A_recording_in_another_key_is_found_and_reported_and_nothing_is_moved()
    {
        ImportedPiece heard = Heard();
        Note[] higher = [.. heard.Notes.Select(note => note with { Pitch = new Pitch(note.Pitch.MidiNumber + 1) })];
        ImportedPiece raised = heard with { Notes = higher, Midi = heard.Midi! with { Notes = higher } };

        (FrameFound found, ImportedPiece written) = RecordingFrame.Heard(raised, Grace(), "Amazing Grace");

        Assert.Equal(1, found.Transposed);
        Assert.Empty(found.Grid!.Reference!.Keys);
        Assert.Contains("запись на полтона выше нот", found.Grid.Describe(Words.Russian), StringComparison.Ordinal);
        Assert.Equal(higher.Select(note => note.Pitch), written.Notes.Select(note => note.Pitch));
    }

    [Fact]
    public void Notes_matching_less_than_half_are_not_applied_and_the_player_sees_why()
    {
        ImportedPiece heard = Heard();

        (FrameFound found, ImportedPiece written) = RecordingFrame.Heard(heard, Notes("Scan", "Fixtures", "copisteria-promenade-page-1.musicxml"), "Promenade");

        Assert.Null(found.Grid);
        Assert.True(found.MatchedPercent < RecordingFrame.LeastMatchedPercent, $"{found.MatchedPercent} %");
        Assert.Equal($"Совпало {found.MatchedPercent} % нот — ноты записаны по записи", found.Refusal(Words.Russian));
        Assert.Null(written.Bars?.Reference);
        Assert.Null(new FrameFound(new BarGrid(Tick.Zero, 125_000, TimeSignature.CommonTime, [0]), 80, 0).Refusal(Words.English));
    }

    [Fact]
    public void The_metre_and_pickup_the_player_entered_win_over_the_Notes()
    {
        (FrameFound found, ImportedPiece written) = RecordingFrame.Heard(Heard(), Grace(), "Amazing Grace", new GridHint(new TimeSignature(6, 8), null) { Pickup = 0 });

        Assert.True(found.Grid!.Reference!.BarsEntered);
        Assert.False(written.Meter.HasPickup);
        Assert.Equal(new TimeSignature(6, 8), written.Meter.BarAt(Tick.Zero).Signature);
        Assert.All(found.Grid.Reference.Numbers, number => Assert.Null(number.Printed));
    }

    [Fact]
    public void A_bar_the_performer_inserts_is_numbered_after_the_bar_before()
    {
        Assert.Equal("12а", new GridBarNumber(12, 1).Text(Words.Russian));
        Assert.Equal("12b", new GridBarNumber(12, 2).Text(Words.English));
        Assert.Equal("", new GridBarNumber(null).Text(Words.Russian));
        var reference = new GridReference("print", [], [new GridBarNumber(null), new GridBarNumber(3), new GridBarNumber(3, 1)]);
        Assert.Equal((1, 1), (reference.BarsOutside, reference.BarsInserted));
    }
}