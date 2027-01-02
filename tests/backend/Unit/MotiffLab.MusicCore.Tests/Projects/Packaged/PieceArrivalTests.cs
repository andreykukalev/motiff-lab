using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Packaged;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects.Packaged;

/// <summary>A piece of a package put into the library (decision record 0051, section 6).</summary>
public class PieceArrivalTests
{
    private static readonly DateTimeOffset s_sent = new(2027, 1, 12, 9, 0, 0, TimeSpan.Zero);

    private static readonly DateTimeOffset s_now = s_sent.AddDays(1);

    private static readonly IReadOnlySet<string> s_library = new HashSet<string> { "p_0001", "p_pdf" };

    private static readonly PackageHeader s_header = new("1.39", s_sent, PackageFor.Another) { Signature = "Ирина Смирнова" };

    /// <summary>The sender's piece: scanned from a PDF with a bookmark on its page, a phrase, a margin note and a bookmark in the notes.</summary>
    private static Project Sent() => OriginalOperationsTests.ScannedPdf() with
    {
        Phrases = OwnPhrases.Of([new TickSpan(new Tick(0), 960)], [], [], [], null, false),
        Bookmarks = [new Bookmark("b_1", "Начало", BookmarkCategory.PractiseId, new TickSpan(new Tick(0), 960), false, s_sent)],
        Marks = Marks.Empty.AddNote(new MarginNote("n_0001", new TickSpan(new Tick(0), 960), "не спешить", s_sent)),
    };

    /// <summary>The same notes and PDF here, with the musician's own correction taken back and a note of theirs.</summary>
    private static Project Mine() => OriginalOperationsTests.ScannedPdf() with
    {
        Id = "p_mine",
        Edits = NoteEditLog.Empty,
        Marks = Marks.Empty.AddNote(new MarginNote("n_0001", new TickSpan(new Tick(960), 960), "моё", s_sent)),
    };

    private sealed record Arrived(Project Piece, PackagedPiece Row, Func<string, byte[]?> Bytes);

    /// <summary>What the package of <paramref name="sent"/> gives back where it is opened.</summary>
    private static Arrived Through(Project sent, bool marks = true, bool pdf = true, PackageFor whom = PackageFor.Another)
    {
        var file = new MemoryStream();
        using (var writer = new PackageWriter(file, s_header with { For = whom }, static (_, _) => throw new InvalidOperationException()))
        {
            writer.Add(sent, pdf ? new HashSet<string> { PieceOriginal.DocumentId } : new HashSet<string>(), marks);
            writer.Finish();
        }

        file.Position = 0;
        PackageReader package = PackageReader.Open(file);
        return new Arrived(package.Piece(0), package.Manifest.Pieces[0], sha =>
        {
            var to = new MemoryStream();
            package.CopyFile(sha, to);
            return to.ToArray();
        });
    }

    private static Project Added(Arrived arrived, PackageHeader? header = null) =>
        PieceArrival.AsNew(arrived.Piece, arrived.Row, header ?? s_header, arrived.Bytes, s_library, IdSource.Numbered, s_now);

    [Fact]
    public void A_new_piece_has_its_pdf_on_the_same_pages_and_the_senders_marks_as_a_layer()
    {
        Project sent = Sent();

        Project added = OriginalOperationsTests.RoundTrip(Added(Through(sent)));

        Assert.Equal(("p_0002", s_now, s_now), (added.Id, added.CreatedAt, added.LastOpened));
        Assert.Equal(sent.Source, added.Source);
        Assert.Equal(sent.Edits.Edits, added.Edits.Edits);
        Assert.Equal(OriginalOperationsTests.s_pdf, added.Document);
        Assert.Equal(sent.DocumentPages, added.DocumentPages);
        Assert.False(SharedPiece.HasMarks(added), "nothing of the sender's is the musician's own");
        ReceivedMarks layer = Assert.Single(added.Received);
        Assert.Equal(("Ирина Смирнова", s_sent, added.NotesId), (layer.Signature, layer.At, layer.Notes));
        Assert.Equal((sent.Marks, sent.Phrases), (layer.Marks, layer.Phrases));
        Assert.Equal(sent.Bookmarks, layer.Bookmarks);
        Assert.Equal(sent.DocumentMarks, layer.Pages[PieceOriginal.DocumentId]);
    }

    [Fact]
    public void A_piece_of_photos_comes_with_them()
    {
        Project sent = Project.CreateDocument("p_1", "Ноктюрн.pdf", OriginalOperationsTests.s_pdf, s_sent);
        sent = sent.WithOriginal(sent.FindOriginal(PieceOriginal.DocumentId)! with { Kind = OriginalKind.Images });

        Project added = OriginalOperationsTests.RoundTrip(Added(Through(sent)));

        Assert.Equal(OriginalOperationsTests.s_pdf, added.Document);
        Assert.Equal(OriginalKind.Images, added.FindOriginal(PieceOriginal.DocumentId)?.Kind);
    }

    [Fact]
    public void A_piece_sent_without_marks_has_no_layer() => Assert.Empty(Added(Through(Sent(), marks: false)).Received);

    [Fact]
    public void Marks_on_a_pdf_that_stayed_with_the_sender_wait_for_it()
    {
        Project added = Added(Through(Sent(), pdf: false));

        Assert.Null(added.Document);
        Assert.Equal(Sent().DocumentMarks, added.Received[0].Pages[PieceOriginal.DocumentId]);
        Assert.Equal(PieceOriginal.DocumentId, added.AddOriginal(new PieceOriginal("src_new", OriginalKind.Pdf, "Nocturne.pdf", OriginalKept.File, s_now), OriginalOperationsTests.s_pdf, Sent().DocumentPages).FindOriginal(PieceOriginal.DocumentId)?.Id);
    }

    [Fact]
    public void Beside_a_piece_that_is_here_come_only_the_senders_marks()
    {
        Project mine = Mine();
        Project arriving = Through(Sent()).Piece;

        Assert.True(PieceArrival.IsHere(arriving, mine, PackageFor.Another));
        Project beside = PieceArrival.Beside(mine, arriving, s_header, IdSource.Numbered);

        Assert.Equal(ProjectFile.Write(mine), ProjectFile.Write(beside with { Received = [] }));
        Assert.Equal((mine.NotesId, "Ирина Смирнова"), (beside.Received[0].Notes, beside.Received[0].Signature));
        Project twice = PieceArrival.Beside(beside, arriving, s_header, IdSource.Numbered);
        Assert.Equal(2, twice.Received.Select(static layer => layer.Id).Distinct().Count());
    }

    [Fact]
    public void Without_marks_in_the_package_the_piece_that_is_here_stays_the_same()
    {
        Project mine = Mine();

        Assert.Same(mine, PieceArrival.Beside(mine, Through(Sent(), marks: false).Piece, s_header, IdSource.Numbered));
    }

    [Fact]
    public void The_marks_stand_on_the_same_notes_where_they_are_not_the_working_ones()
    {
        Project mine = Mine();
        Project other = mine.AddNotes(new OtherNotes("n_2", "b.musicxml", [.. mine.Source, (byte)'\n'], new NotesProvenance(NotesProvenance.Import))).MakeWorking("n_2", out _);

        Project beside = PieceArrival.Beside(other, Through(Sent()).Piece, s_header, IdSource.Numbered);

        Assert.Equal("n_2", beside.NotesId);
        Assert.Equal(mine.NotesId, Assert.Single(beside.Received).Notes);
    }

    [Fact]
    public void Other_notes_of_the_same_pdf_are_another_piece()
    {
        Project arriving = Through(Sent()).Piece;

        Assert.False(PieceArrival.IsHere(arriving, Mine() with { Source = [.. Mine().Source, (byte)' '] }, PackageFor.Another));
        Assert.False(PieceArrival.IsHere(arriving, Project.CreateDocument("p_1", "Ноктюрн.pdf", OriginalOperationsTests.s_pdf, s_now), PackageFor.Another));
    }

    [Fact]
    public void A_pdf_alone_is_here_when_a_piece_has_the_same_file_and_its_marks_find_it()
    {
        Project pdf = Project.CreateDocument("p_1", "Ноктюрн.pdf", OriginalOperationsTests.s_pdf, s_sent) with { DocumentMarks = Sent().DocumentMarks };
        Arrived arrived = Through(pdf);

        Assert.True(PieceArrival.IsHere(arrived.Piece, Mine(), PackageFor.Another));
        ReceivedMarks layer = Assert.Single(PieceArrival.Beside(Mine(), arrived.Piece, s_header, IdSource.Numbered).Received);

        Assert.Null(layer.Notes);
        Assert.Equal(pdf.DocumentMarks, layer.Pages[PieceOriginal.DocumentId]);
        Assert.Equal(OriginalOperationsTests.s_pdf, Added(arrived).Document);
    }

    [Fact]
    public void My_own_piece_comes_whole_under_its_id_and_mine_is_never_touched()
    {
        Project sent = Sent() with { Id = "p_own", Metadata = new PieceMetadata(null, null, ["экзамен"], null) };
        Arrived arrived = Through(sent, whom: PackageFor.Self);
        PackageHeader own = s_header with { For = PackageFor.Self };

        Project added = Added(arrived, own);

        Assert.Equal(("p_own", sent.CreatedAt), (added.Id, added.CreatedAt));
        Assert.Equal((sent.Marks, sent.DocumentMarks), (added.Marks, added.DocumentMarks));
        Assert.Equal(["экзамен"], added.Metadata.Tags);
        Assert.Empty(added.Received);
        Assert.True(PieceArrival.IsHere(arrived.Piece, added, PackageFor.Self));
        Assert.False(PieceArrival.IsHere(arrived.Piece, Mine(), PackageFor.Self));
        Assert.Same(added, PieceArrival.Beside(added, arrived.Piece, own, IdSource.Numbered));
        Assert.Equal("p_0002", PieceArrival.AsNew(arrived.Piece, arrived.Row, own, arrived.Bytes, new HashSet<string> { "p_own", "p_0001" }, IdSource.Numbered, s_now).Id);
    }

    [Fact]
    public void A_file_the_musician_left_is_described_as_not_here()
    {
        Arrived arrived = Through(Sent());

        Project added = PieceArrival.AsNew(arrived.Piece, arrived.Row, s_header, static _ => null, s_library, IdSource.Numbered, s_now);

        Assert.Null(added.Document);
        Assert.Equal(arrived.Row.Files[0], added.FindOriginal(PieceOriginal.DocumentId)?.Sha256);
    }
}