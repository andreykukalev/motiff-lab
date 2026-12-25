using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Import.Vector;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Tests.PaperLayout;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.PaperLayout.PrintedScore;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The lines and pages of the notes in the project file (version 27, decision record 0047): "layout" of a Notes as it is
/// written and read back, left out while nothing is written down, what a later build wrote in it kept, what makes the file
/// damaged, and the lines staying where they are whatever a later engine reads.
/// </summary>
public class LayoutFormatTests
{
    private const string Golden = "v27-layout.motiff.json";

    private static readonly DateTimeOffset s_now = new(2026, 12, 25, 9, 0, 0, TimeSpan.Zero);

    private static ScoreLines Lines(long[] lines, params long[] pages) => new([.. lines.Select(static bar => new Tick(bar * BarTicks))], [.. pages.Select(static bar => new Tick(bar * BarTicks))]);

    /// <summary>Notes read from a PDF of two pages, the musician on three bars a line, the paper's lines and those the app chose kept.</summary>
    private static readonly PieceLayout s_layout = new()
    {
        Choice = LineChoice.Bars,
        BarsInLine = 3,
        Spacing = BarSpacing.Even,
        Kept =
        [
            new KeptLines(LineChoice.Usual, Lines([0, 4], 0)),
            new KeptLines(LineChoice.Source, Lines([0, 2, 5], 0, 5)) { From = LineSource.Pdf, Size = new NoteSize(6.35m, 180.5m) },
            new KeptLines(LineChoice.Bars, Lines([0, 3, 6])),
        ],
    };

    private static Project Piece(PieceLayout? layout) =>
        Project.Create("p_layout", "printed.musicxml", Xml(8, [1, 3, 6], [6]), s_now) with { Layout = layout };

    private static JsonObject Node(byte[] file) => JsonNode.Parse(file)!.AsObject();

    private static JsonObject Notes(JsonObject file) => file["notes"]![0]!.AsObject();

    private static byte[] With(string layout, int version = ProjectFile.Version)
    {
        JsonObject file = Node(ProjectFile.Write(Piece(null)));
        file["version"] = version;
        Notes(file)["layout"] = JsonNode.Parse(layout);
        return Encoding.UTF8.GetBytes(file.ToJsonString());
    }

    [Fact]
    public void The_file_written_is_the_golden_and_reads_back_as_the_same_layout()
    {
        byte[] written = ProjectFile.Write(Piece(s_layout));

        GoldenFiles.AssertIs(Golden, written);
        Assert.Equal(s_layout, ProjectFile.Read(written).Layout);
        Assert.Equal((27, 25), (Node(written)["version"]!.GetValue<int>(), Node(written)["minReader"]!.GetValue<int>()));
        Assert.Equal(
            """{"choice":"bars","barsInLine":3,"spacing":"even","kept":[{"for":"usual","lines":[0,7680],"pages":[0]},{"for":"source","from":"pdf","lines":[0,3840,9600],"pages":[0,9600],"size":{"staff":6.35,"line":180.5}},{"for":"bars","lines":[0,5760,11520]}]}""",
            Notes(Node(written))["layout"]!.ToJsonString());
    }

    [Fact]
    public void Notes_with_nothing_written_down_have_no_layout_in_the_file() =>
        Assert.False(Notes(Node(ProjectFile.Write(Piece(null)))).ContainsKey("layout"));

    [Fact]
    public void Notes_read_without_their_lines_say_so_and_only_then()
    {
        byte[] written = ProjectFile.Write(Piece(new PieceLayout { Spacing = BarSpacing.Dense, Unread = true }));

        Assert.Equal("""{"choice":"usual","spacing":"dense","linesUnread":true,"kept":[]}""", Notes(Node(written))["layout"]!.ToJsonString());
        Assert.True(ProjectFile.Read(written).Layout!.Unread);
    }

    [Theory]
    [InlineData("""[]""")]
    [InlineData("""{}""")]
    [InlineData("""{"choice":"narrow","kept":[]}""")]
    [InlineData("""{"choice":"usual"}""")]
    [InlineData("""{"choice":"bars","kept":[]}""")]
    [InlineData("""{"choice":"bars","barsInLine":0,"kept":[]}""")]
    [InlineData("""{"choice":"bars","barsInLine":17,"kept":[]}""")]
    [InlineData("""{"choice":"usual","barsInLine":4,"kept":[]}""")]
    [InlineData("""{"choice":"usual","spacing":"loose","kept":[]}""")]
    [InlineData("""{"choice":"usual","kept":[{"for":"usual","lines":[]}]}""")]
    [InlineData("""{"choice":"usual","kept":[{"for":"usual","lines":[1920]}]}""")]
    [InlineData("""{"choice":"usual","kept":[{"for":"usual","lines":[0,3840,1920]}]}""")]
    [InlineData("""{"choice":"usual","kept":[{"for":"usual","lines":[0,-1]}]}""")]
    [InlineData("""{"choice":"usual","kept":[{"for":"usual","lines":[0,1920],"pages":[0,3840]}]}""")]
    [InlineData("""{"choice":"usual","kept":[{"for":"bars","lines":[0]}]}""")]
    [InlineData("""{"choice":"usual","kept":[{"for":"usual","lines":[0]},{"for":"usual","lines":[0]}]}""")]
    [InlineData("""{"choice":"source","kept":[{"for":"source","from":"fax","lines":[0]}]}""")]
    [InlineData("""{"choice":"source","kept":[{"for":"source","lines":[0],"size":{"staff":0,"line":180}}]}""")]
    public void A_layout_no_build_writes_makes_the_file_damaged(string layout) =>
        Assert.StartsWith("This project file is damaged", Assert.Throws<ProjectFileException>(() => ProjectFile.Read(With(layout))).Message);

    /// <summary>A later build's choice this one does not know leaves the piece open for reading on its usual lines, and the file as it came.</summary>
    [Fact]
    public void A_later_builds_layout_opens_read_only_and_is_written_back_as_it_was()
    {
        byte[] later = With("""{"choice":"twoStaves","fold":2,"kept":[]}""", ProjectFile.Version + 1);

        Project read = ProjectFile.Read(later);

        Assert.True(read.IsReadOnly);
        Assert.Null(read.Layout);
        Assert.True(JsonNode.DeepEquals(Node(later), Node(ProjectFile.Write(read))));
    }

    /// <summary>
    /// Andrei, 2026-12-25: «Запишите строки в саму пьесу. Следующие обновления приложения и движка нот их не сдвигают». The
    /// piece written by one build opens in one whose reader finds other lines in the same notes: it stands on those written.
    /// </summary>
    [Fact]
    public void The_lines_written_into_the_piece_stay_whatever_a_later_reader_finds_in_the_notes()
    {
        Project project = Piece(s_layout with { Choice = LineChoice.Source, BarsInLine = null, Kept = [.. s_layout.Kept.Take(2)] });
        ImportedPiece otherwise = PrintedScore.Piece(Xml(8, [1, 5], [5]));

        PieceLayout shown = PieceLayout.Of(ProjectFile.Read(ProjectFile.Write(project)), otherwise);

        Assert.Equal([(1, true), (3, false), (6, true)], shown.Shown!.Lines.In(otherwise.Meter, otherwise.End));
    }

    /// <summary>A size measured just under a tenth is written as it is read back, so that a file only opened and saved stays the same.</summary>
    [Fact]
    public void A_size_is_written_the_same_when_read_and_written_again()
    {
        KeptLines source = s_layout.Kept[1] with { Size = NoteSize.Of(7.0999, 190.001) };
        byte[] written = ProjectFile.Write(Piece(s_layout with { Kept = [source] }));

        Assert.Equal(written, ProjectFile.Write(ProjectFile.Read(written)));
    }

    [Fact]
    public void Lines_written_down_once_are_not_written_again()
    {
        PieceLayout first = PieceLayout.Usual.Keeping(Lines([0, 4]));

        Assert.Equal(first, first.Keeping(Lines([0, 3, 6], 0)));
        // Its pages were not told yet: they are taken once, with the same lines.
        PieceLayout paged = first.Keeping(Lines([0, 4], 0, 4));
        Assert.Equal(Lines([0, 4], 0, 4), paged.Shown!.Lines);
        Assert.Equal(paged, paged.Keeping(Lines([0, 4], 0)));
    }

    [Fact]
    public void Another_choice_keeps_the_lines_of_the_others_but_counts_a_number_of_bars_again()
    {
        PieceLayout four = s_layout.Choosing(LineChoice.Bars, 4);

        Assert.Null(four.Shown);
        Assert.Equal([LineChoice.Usual, LineChoice.Source], four.Kept.Select(static kept => kept.For));
        Assert.Equal(s_layout.Kept[1], four.Choosing(LineChoice.Source, null).Shown);
    }

    [Fact]
    public void Notes_just_read_stand_on_the_lines_of_their_paper_dense()
    {
        PieceLayout pdf = PieceLayout.OfReading(PrintedScore.Piece(Xml(8, [1, 3, 6], [6], defaults: A4)), VectorReader.EngineAndVersion);

        Assert.Equal((LineChoice.Source, BarSpacing.Dense, false), (pdf.Choice, pdf.Spacing, pdf.Unread));
        Assert.Equal(new KeptLines(LineChoice.Source, Lines([0, 2, 5], 0, 5)) { From = LineSource.Pdf, Size = new NoteSize(7, 182) }, Assert.Single(pdf.Kept));
        Assert.Equal(LineSource.Scan, PieceLayout.OfReading(PrintedScore.Piece(Xml(8, [1, 3])), "homr 0.6").Kept[0].From);

        PieceLayout unread = PieceLayout.OfReading(PrintedScore.Piece(Xml(8, [])), "homr 0.6");
        Assert.Equal((LineChoice.Usual, true, 0), (unread.Choice, unread.Unread, unread.Kept.Count));
    }

    /// <summary>Of two copies of a piece the one changed says how it is laid out, the lines only the other wrote are not lost, and nothing is a conflict.</summary>
    [Fact]
    public void Two_copies_of_the_piece_come_together_without_a_conflict()
    {
        Project @base = Piece(PieceLayout.Usual.Keeping(Lines([0, 4], 0)));
        Project here = @base with { Layout = @base.Layout! with { Spacing = BarSpacing.Dense } };
        Project online = @base with { Layout = s_layout };

        MergedProject same = Assert.IsType<MergedProject>(ProjectMerge.Merged(@base, online, @base));
        MergedProject both = Assert.IsType<MergedProject>(ProjectMerge.Merged(here, online, @base));

        Assert.Equal(s_layout, same.Project.Layout);
        Assert.Empty(both.Conflicts);
        Assert.Equal((LineChoice.Usual, BarSpacing.Dense), (both.Project.Layout!.Choice, both.Project.Layout.Spacing));
        Assert.Equal([LineChoice.Usual, LineChoice.Source], both.Project.Layout.Kept.Select(static kept => kept.For));
    }

    /// <summary>A recording's bars written again on one device: the lines of either copy stand only in its own bars.</summary>
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Two_copies_with_a_recording_in_other_bars_keep_their_own_lines(bool rewrittenLast)
    {
        byte[] midi = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "Transcription", "Fixtures", "transkun-fur-elise.mid"));
        Project heard = Project.Create("p_heard", "heard.mid", midi, s_now) with { Transcription = new TranscriptionOrigin("transkun 2") };
        BarGrid found = heard.FindBars()!;
        Project before = heard.ChangeBars(found) with { Layout = PieceLayout.Usual.Keeping(Lines([0, 4], 0)) };
        Project after = before.ChangeBars(before.FindBars(found.Signature, found.StepsPerBeat * 2)!);
        // Saved first, it had its new lines written down already; saved last, none yet.
        after = rewrittenLast ? after : after with { Layout = after.Layout!.Keeping(Lines([0, 9], 0)) };
        Project played = before.AddResumePoint(ResumePoint.Start(before.NextResumePointId(IdSource.Numbered), s_now));

        Project kept = ProjectSync.Resolve(after, rewrittenLast ? s_now.AddMinutes(9) : s_now, played, s_now.AddMinutes(5), ProjectMergeTests.CopyTitle, "p_copy", null, before).Kept;

        Assert.Equal((rewrittenLast ? after : before).Transcription, kept.Transcription);
        Assert.Equal((rewrittenLast ? after : before).Layout, kept.Layout);
        // A build before 27 online wrote the bars again and dropped the layout: this device's lines are not put into its bars.
        Assert.Null(LaterAdditions.Kept(after with { Layout = null }, before).Layout);
        Assert.Equal(before.Layout, LaterAdditions.Kept(before with { Layout = null }, before).Layout);
    }

    /// <summary>A build before 27 on another device saves the piece without its layout: this device's is kept for the same notes.</summary>
    [Fact]
    public void A_copy_an_earlier_build_saved_online_does_not_take_the_lines_away()
    {
        SyncResolution resolved = ProjectSync.Resolve(Piece(s_layout), s_now, Piece(null), s_now.AddMinutes(5), ProjectMergeTests.CopyTitle, "p_copy", null, Piece(s_layout));

        Assert.Equal(s_layout, resolved.Kept.Layout);
    }

    [Fact]
    public void Notes_made_the_working_ones_bring_their_own_layout_and_take_the_others_back()
    {
        Project project = Piece(s_layout).AddNotes(new OtherNotes("n_2", "other.musicxml", Xml(8, [1, 5]), new NotesProvenance(NotesProvenance.Import)) { Layout = PieceLayout.Usual });

        Project swapped = ProjectFile.Read(ProjectFile.Write(project.MakeWorking("n_2", out _)));

        Assert.Equal(PieceLayout.Usual, swapped.Layout);
        Assert.Equal(s_layout, Assert.Single(swapped.Sources.Notes).Layout);
    }
}