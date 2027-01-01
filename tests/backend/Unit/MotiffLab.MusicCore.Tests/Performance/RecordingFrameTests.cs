using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Tests.Import.Transcription;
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

    private static ImportedPiece Heard(string name) =>
        PieceImporter.Import("heard.mid", File.ReadAllBytes(Fixture("Transcription", "Fixtures", $"transkun-{name}-played.mid"))).Piece!;

    /// <summary>The notes heard changed as a performer would have played otherwise, in the piece and in the engine's MIDI alike.</summary>
    private static ImportedPiece Played(ImportedPiece heard, Func<IReadOnlyList<Note>, IReadOnlyList<Note>> change)
    {
        IReadOnlyList<Note> notes = change(heard.Notes), midi = change(heard.Midi!.Notes);
        Tick end = new(notes.Max(note => note.Span.End.Value));
        return heard with { Notes = notes, End = end, Midi = heard.Midi with { Notes = midi, End = end } };
    }

    private static TickSpan Later(TickSpan span, long by) => new(new Tick(span.Onset.Value + by), span.Duration);

    /// <summary>The engine's tick at a second of the recording.</summary>
    private static long TickAt(ImportedPiece heard, double seconds) => HeardClock.OfEngine(heard.Midi!).TickAt((long)(seconds * 1e6)).Value;

    /// <summary>Every note heard sounds, written on the frame, within a tick of when the engine heard it (decision record 0037, section 2).</summary>
    private static void AssertTimesKept(ImportedPiece heard, ImportedPiece written)
    {
        HeardClock engine = HeardClock.OfEngine(heard.Midi!), clock = HeardClock.Of(written, heard.Midi!);
        Dictionary<string, Note> kept = written.Notes.ToDictionary(note => note.Id);
        foreach (Note note in heard.Notes)
        {
            Tick at = kept[note.Id].Span.Onset;
            long tick = clock.MicrosecondsAt(new Tick(at.Value + 1)) - clock.MicrosecondsAt(at) + engine.MicrosecondsAt(new Tick(note.Span.Onset.Value + 1)) - engine.MicrosecondsAt(note.Span.Onset);
            Assert.InRange(clock.MicrosecondsAt(at) - engine.MicrosecondsAt(note.Span.Onset), -tick, tick);
        }
    }

    /// <summary>Amazing Grace after ten seconds played freely, notes the Notes do not have.</summary>
    private static ImportedPiece FreeIntro()
    {
        long seconds = TickAt(Heard(), 10);
        return Played(Heard(), notes => [
            .. Enumerable.Range(0, 25).Select(k => new Note
            {
                Id = $"free_{k}",
                Pitch = new Pitch(new[] { 61, 63, 65, 68, 70 }[k % 5]),
                Span = new TickSpan(new Tick(k * seconds / 25), seconds / 40),
                Velocity = 60,
                Track = 0,
                Attribution = Attribution.Imported,
            }),
            .. notes.Select(note => note with { Span = Later(note.Span, seconds) })]);
    }

    /// <summary>The second a bar of Amazing Grace was played at, from the truth.</summary>
    private static double BarAt(int bar) => RecordingTruth.Read(File.ReadAllText(Fixture("Transcription", "Fixtures", "transkun-amazing-grace-played.truth.json")))
        .Beats.First(beat => beat.Bar == bar && beat.Index == 0).Seconds;

    [Fact]
    public void The_bars_their_numbers_pickup_and_key_come_from_the_Notes_and_say_so()
    {
        ImportedPiece heard = Heard();

        (FrameFound found, _, ImportedPiece written) = RecordingFrame.Heard(heard, Grace(), "Amazing Grace (MusicXML)");

        GridReference reference = found.Grid!.Reference!;
        Assert.Null(found.Refusal(Words.Russian));
        Assert.True(reference.MatchedPercent >= 90, $"{reference.MatchedPercent} %");
        Assert.Equal(0, reference.Transposed);
        Assert.Equal([0, .. Enumerable.Range(1, 16)], reference.Numbers.Take(17).Select(number => number.Printed ?? -1));
        Assert.True(written.Meter.HasPickup);
        Assert.Equal(new TimeSignature(3, 4), written.Meter.BarAt(new Tick(written.Meter.PickupDuration)).Signature);
        Assert.Equal(1, Assert.Single(written.Keys).Fifths);
        Assert.Contains("выведены из нот «Amazing Grace (MusicXML)»", written.Report.Issues.Single(issue => issue.Code == BarGrid.IssueCode).Text(Words.Russian), StringComparison.Ordinal);
        Assert.Equal(found, RecordingFrame.Find(heard, Grace(), "Amazing Grace (MusicXML)"));
    }

    [Fact]
    public void Every_note_keeps_its_pitch_and_its_time()
    {
        foreach ((ImportedPiece heard, ImportedPiece notes) in new[]
        {
            (Heard(), Grace()),
            (Heard("fur-elise"), Notes("MusicXml", "Fixtures", "FurElise.musicxml")),
            (Heard("promenade"), Notes("Scan", "Fixtures", "copisteria-promenade-page-1.musicxml")),
        })
        {
            ImportedPiece written = RecordingFrame.Heard(heard, notes, "print").Piece;

            Assert.Equal(heard.Notes.Select(note => (note.Id, note.Pitch)), written.Notes.Select(note => (note.Id, note.Pitch)));
            AssertTimesKept(heard, written);
        }
    }

    [Fact]
    public void A_bar_played_twice_is_numbered_after_the_bar_before()
    {
        ImportedPiece heard = Heard();
        long from = TickAt(heard, BarAt(5)), to = TickAt(heard, BarAt(6)), by = to - from;
        ImportedPiece twice = Played(heard, notes => [.. notes.Select(note => note.Span.Onset.Value >= to ? note with { Span = Later(note.Span, by) } : note),
            .. notes.Where(note => note.Span.Onset.Value >= from && note.Span.Onset.Value < to).Select(note => note with { Id = note.Id + "x", Span = Later(note.Span, by) })]);

        (FrameFound found, _, ImportedPiece written) = RecordingFrame.Heard(twice, Grace(), "Amazing Grace");

        GridReference reference = found.Grid!.Reference!;
        Assert.Equal(1, reference.BarsInserted);
        Assert.Contains(reference.Numbers, number => number is { Printed: 4 or 5, Inserted: 1 });
        Assert.Equal(17, reference.Numbers.Count(number => number.Inserted == 0 && number.Printed is not null));
        AssertTimesKept(twice, written);
    }

    [Fact]
    public void Free_playing_before_the_Notes_is_outside_them_on_its_own_grid_at_the_tempo_entered()
    {
        ImportedPiece free = FreeIntro();

        (FrameFound found, _, ImportedPiece written) = RecordingFrame.Heard(free, Grace(), "Amazing Grace");
        BarGrid slow = RecordingFrame.Find(free, Grace(), "Amazing Grace", new GridHint(null, 40)).Grid!;

        Assert.True(found.Grid!.Reference!.BarsOutside >= 3, string.Join(" ", found.Grid.Reference.Numbers));
        Assert.Contains("по записи, вне опоры", found.Grid.Describe(Words.Russian), StringComparison.Ordinal);
        Assert.InRange(found.Grid.BeatAt(1) - found.Grid.BeatAt(0), 600_000, 1_100_000);
        Assert.InRange(slow.BeatAt(1) - slow.BeatAt(0), 1_200_000, 1_800_000);
        Assert.Equal(found.Grid.Reference.Numbers.SkipWhile(number => number.Printed is null), slow.Reference!.Numbers.SkipWhile(number => number.Printed is null));
        AssertTimesKept(free, written);
    }

    [Fact]
    public void A_repeat_played_writes_the_Notes_bars_again()
    {
        GridReference reference = RecordingFrame.Find(Heard("fur-elise"), Notes("MusicXml", "Fixtures", "FurElise.musicxml"), "Für Elise").Grid!.Reference!;

        Assert.True(reference.Numbers.Count(number => number == new GridBarNumber(12)) >= 2, string.Join(" ", reference.Numbers.Select(number => number.Text(Words.English))));
    }

    /// <summary>
    /// The seams of the frame are rows of «Проверить» (0037, section 7; v1.8 з-5), every one flagged: where the bars come to
    /// the Notes after free playing, and where a repeat takes the Notes back, with the Notes' numbers either side.
    /// </summary>
    [Fact]
    public void The_seams_of_the_frame_are_Check_rows_in_both_languages()
    {
        (FrameFound free, _, ImportedPiece intro) = RecordingFrame.Heard(FreeIntro(), Grace(), "Amazing Grace");
        (FrameFound again, _, ImportedPiece repeat) = RecordingFrame.Heard(Heard("fur-elise"), Notes("MusicXml", "Fixtures", "FurElise.musicxml"), "Für Elise");

        CheckFlag back = Assert.Single(CheckFlag.FromTranscription(new TranscriptionOrigin("transkun", free.Grid), [], intro), flag => flag.Reason == CheckReason.ReferenceBack);
        IReadOnlyList<GridBarNumber> numbers = free.Grid!.Reference!.Numbers;
        Assert.Equal(intro.Meter.FirstBarNumber + numbers.TakeWhile(number => number.Printed is null).Count(), back.Bar);
        // The first bars on the Notes after free playing come to them, not back to them.
        Assert.Equal($"Опора: с такта {back.Bar} такты по нотам", back.Describe(Words.Russian, new TranscriptionOrigin("transkun", free.Grid)));
        Assert.Equal($"Reference: from bar {back.Bar} the bars follow the Notes", back.Describe(Words.English, new TranscriptionOrigin("transkun", free.Grid)));
        // After bars on the Notes, a stretch by the recording and the Notes again: «снова».
        GridReference returned = new(free.Grid.Reference!.Source, [], [new GridBarNumber(1), new GridBarNumber(null), new GridBarNumber(null), new GridBarNumber(2)]);
        CheckFlag returnFlag = new(4, CheckSource.Transcription, CheckReason.ReferenceBack, false);
        Assert.Equal("Шов опоры: с такта 4 снова по нотам", returnFlag.Describe(Words.Russian, new TranscriptionOrigin("transkun", free.Grid with { Reference = returned })));
        Assert.Equal("Шов опоры", CheckFlag.NameOf(CheckReason.ReferenceBack, Words.Russian));

        CheckFlag[] jumps = [.. CheckFlag.FromTranscription(new TranscriptionOrigin("transkun", again.Grid), [], repeat).Where(flag => flag.Reason == CheckReason.ReferenceJump)];
        Assert.NotEmpty(jumps);
        IReadOnlyList<GridBarNumber> played = again.Grid!.Reference!.Numbers;
        int at = jumps[0].Bar - repeat.Meter.FirstBarNumber;
        Assert.True(played[at].Printed != played[at - 1].Printed + 1 && played[at].Inserted == 0);
        Assert.Equal($"Переход в нотах: такт {played[at - 1].Text(Words.Russian)} → {played[at].Text(Words.Russian)}", jumps[0].Describe(Words.Russian, new TranscriptionOrigin("transkun", again.Grid)));
        Assert.Equal($"Jump in the Notes: bar {played[at - 1].Text(Words.English)} → {played[at].Text(Words.English)}", jumps[0].Describe(Words.English, new TranscriptionOrigin("transkun", again.Grid)));
    }

    /// <summary>
    /// A seam's bar and its index in the frame's numbers are one rule both ways (review of з-5): the grid's first bar is 0
    /// after its pickup, else 1, as the meter it lays.
    /// </summary>
    [Theory]
    [InlineData(0, 3)]
    [InlineData(4, 2)]
    public void A_jumps_bar_is_its_place_in_the_frame_from_the_grids_first_bar(int pickup, int bar)
    {
        GridReference jumped = new("Notes", [], [new GridBarNumber(1), new GridBarNumber(2), new GridBarNumber(1)]);
        var grid = new BarGrid(Tick.Zero, 125_000, TimeSignature.CommonTime, [pickup], null, 4) { Reference = jumped };

        CheckFlag flag = new(bar, CheckSource.Transcription, CheckReason.ReferenceJump, false);

        Assert.Equal("Переход в нотах: такт 2 → 1", flag.Describe(Words.Russian, new TranscriptionOrigin("transkun", grid)));
        Assert.Equal("Переход в нотах: такты идут с другого такта нот", new CheckFlag(bar + 1, CheckSource.Transcription, CheckReason.ReferenceJump, false)
            .Describe(Words.Russian, new TranscriptionOrigin("transkun", grid)));
    }

    [Fact]
    public void The_Notes_metre_changes_are_the_grids()
    {
        BarGrid grid = RecordingFrame.Find(Heard("promenade"), Notes("Scan", "Fixtures", "copisteria-promenade-page-1.musicxml"), "Promenade").Grid!;

        Assert.NotEmpty(grid.Meters);
    }

    [Fact]
    public void A_recording_in_another_key_is_found_and_reported_and_nothing_is_moved()
    {
        ImportedPiece raised = Played(Heard(), notes => [.. notes.Select(note => note with { Pitch = new Pitch(note.Pitch.MidiNumber + 1) })]);

        (FrameFound found, _, ImportedPiece written) = RecordingFrame.Heard(raised, Grace(), "Amazing Grace");

        Assert.Equal(1, found.Grid!.Reference!.Transposed);
        Assert.Empty(found.Grid.Reference.Keys);
        Assert.Contains("запись на полтона выше нот", found.Grid.Describe(Words.Russian), StringComparison.Ordinal);
        Assert.Equal(raised.Notes.Select(note => note.Pitch), written.Notes.Select(note => note.Pitch));
    }

    [Fact]
    public void Notes_matching_less_than_half_are_not_applied_and_the_player_sees_why()
    {
        (FrameFound found, _, ImportedPiece written) = RecordingFrame.Heard(Heard(), Notes("Scan", "Fixtures", "copisteria-promenade-page-1.musicxml"), "Promenade");

        Assert.Null(found.Grid);
        Assert.True(found.RefusedAt < RecordingFrame.LeastMatchedPercent, $"{found.RefusedAt} %");
        Assert.Equal($"Совпало {found.RefusedAt} % нот — ноты записаны по записи", found.Refusal(Words.Russian));
        Assert.Null(written.Bars?.Reference);
    }

    [Fact]
    public void The_metre_and_pickup_the_player_entered_win_over_the_Notes()
    {
        (FrameFound found, _, ImportedPiece written) = RecordingFrame.Heard(Heard(), Grace(), "Amazing Grace", new GridHint(new TimeSignature(6, 8), null) { Pickup = 0 });

        Assert.True(found.Grid!.Reference!.BarsEntered);
        Assert.False(written.Meter.HasPickup);
        Assert.Equal(new TimeSignature(6, 8), written.Meter.BarAt(Tick.Zero).Signature);
        Assert.All(found.Grid.Reference.Numbers, number => Assert.Null(number.Printed));
        Assert.All(found.Grid.Reference.Places, Assert.Null);
    }

    [Fact]
    public void Each_bar_of_the_Notes_gives_its_rhythm_and_a_bar_outside_them_none()
    {
        ImportedPiece free = FreeIntro();

        GridReference reference = RecordingFrame.Find(free, Grace(), "Amazing Grace").Grid!.Reference!;

        Assert.Equal(reference.Numbers.Count, reference.Places.Count);
        Assert.All(reference.Numbers.Zip(reference.Places), bar => Assert.Equal(bar.First is { Printed: not null, Inserted: 0 }, bar.Second is not null));
        Bar first = Grace().Meter.GetBar(1);
        Assert.Equal(BeatPlaces.Of(first, Grace().Notes), reference.Places[reference.Numbers.ToList().IndexOf(new GridBarNumber(1))]);
        Assert.Equal(CanonicalTime.TicksPerQuarter, reference.Places.OfType<BeatPlaces>().First().Beat);
    }

    [Fact]
    public void A_quiet_note_or_overtone_heard_where_the_Notes_have_no_such_pitch_is_grey_and_counted()
    {
        // Just after an anchor, in its group: an overtone of the note heard there; at another, a loud note the Notes do not have.
        IReadOnlyList<Anchor> anchors = RecordingFrame.Find(Heard(), Grace(), "Amazing Grace").Grid!.Reference!.Anchors;
        Note At(Anchor anchor, string id, int above, int velocity)
        {
            long at = TickAt(Heard(), anchor.Microseconds / 1e6);
            Note sung = Heard().Notes.MinBy(note => Math.Abs(note.Span.Onset.Value - at))!;
            return sung with { Id = id, Pitch = new Pitch(sung.Pitch.MidiNumber + above), Span = new TickSpan(new Tick(at + 10), sung.Span.Duration), Velocity = velocity };
        }

        // At a third anchor a note the Notes have there, heard quietly: matched, so not grey.
        Note quiet = At(anchors[30], "quiet", 0, PerformanceComparison.QuietVelocity - 5);
        ImportedPiece heard = Played(Heard(), notes => [.. notes, At(anchors[20], "overtone", 19, 10), At(anchors[40], "loud", 1, 110), quiet]);

        (FrameFound found, _, ImportedPiece written) = RecordingFrame.Heard(heard, Grace(), "Amazing Grace");

        GridReference reference = found.Grid!.Reference!;
        Assert.Contains("overtone", reference.Overtones);
        Assert.DoesNotContain("loud", reference.Overtones);
        Assert.DoesNotContain("quiet", reference.Overtones);
        Assert.Contains(written.Notes, note => note.Id == "overtone");
        Assert.Equal($"Вероятных призвуков: {reference.Overtones.Count} (серые)", reference.OvertonesLine(Words.Russian));
        Assert.Equal($"Likely overtones: {reference.Overtones.Count} (grey)", reference.OvertonesLine(Words.English));
        Assert.Null(new GridReference("Notes", [], []).OvertonesLine(Words.Russian));
    }

    [Fact]
    public void An_inserted_bars_number_is_written_with_a_letter_in_each_language()
    {
        Assert.Equal("12а", new GridBarNumber(12, 1).Text(Words.Russian));
        Assert.Equal("12b", new GridBarNumber(12, 2).Text(Words.English));
        Assert.Equal("", new GridBarNumber(null).Text(Words.Russian));
    }

    [Theory]
    [InlineData(TextLanguage.Russian, 28, "12я", "12а")]
    [InlineData(TextLanguage.English, 26, "12z", "12a")]
    public void The_letters_of_inserted_bars_start_again_past_the_alphabet(TextLanguage language, int letters, string last, string next)
    {
        var words = new Words(language);
        Assert.Equal(last, new GridBarNumber(12, letters).Text(words));
        Assert.Equal(next, new GridBarNumber(12, letters + 1).Text(words));
    }
}