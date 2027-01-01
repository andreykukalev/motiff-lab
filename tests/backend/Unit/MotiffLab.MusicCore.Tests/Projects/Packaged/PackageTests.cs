using System.IO.Compression;
using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Packaged;

namespace MotiffLab.MusicCore.Tests.Projects.Packaged;

/// <summary>A package written and read again, and the packages that do not open (docs/package-file.md).</summary>
public class PackageTests
{
    private static readonly DateTimeOffset s_now = new(2027, 1, 12, 9, 0, 0, TimeSpan.Zero);

    private static readonly byte[] s_sound = [.. Enumerable.Range(0, 3_000).Select(static value => (byte)(value * 7))];

    private static readonly IReadOnlySet<string> s_files = new HashSet<string> { PieceOriginal.DocumentId, PieceOriginal.RecordingId };

    private static PackageHeader Header(PackageFor whom = PackageFor.Another) => new("1.39", s_now, whom) { Signature = " Ирина  Смирнова " };

    /// <summary>A scanned PDF with a mark on its page and a recording whose sound is beside the project file, its fingerprint not known.</summary>
    private static Project Piece(string id = "p_pdf") => (OriginalOperationsTests.ScannedPdf() with { Id = id })
        .WithOriginal(new PieceOriginal(PieceOriginal.RecordingId, OriginalKind.Audio, "Концерт в зале.m4a", OriginalKept.Device, s_now));

    private static Stream Sound(Project project, PieceOriginal original) => new MemoryStream(s_sound);

    private static MemoryStream Written(PackageHeader header, Action<PackageWriter> add)
    {
        var file = new MemoryStream();
        using (var writer = new PackageWriter(file, header, Sound))
        {
            add(writer);
            writer.Finish();
        }

        file.Position = 0;
        return file;
    }

    private static MemoryStream OnePiece(bool marks = true) => Written(Header(), writer => writer.Add(Piece(), s_files, marks));

    /// <summary>The package with one entry of its archive changed, or taken out when <paramref name="change"/> gives null.</summary>
    private static MemoryStream Changed(MemoryStream package, string name, Func<byte[], byte[]?> change)
    {
        using (var archive = new ZipArchive(package, ZipArchiveMode.Update, leaveOpen: true))
        {
            ZipArchiveEntry entry = archive.GetEntry(name)!;
            byte[]? bytes = change(PackageArchive.Bytes(entry, long.MaxValue));
            entry.Delete();
            if (bytes is not null)
            {
                using Stream to = archive.CreateEntry(name).Open();
                to.Write(bytes);
            }
        }

        package.Position = 0;
        return package;
    }

    private static MemoryStream Manifest(Action<JsonObject> change) => Changed(OnePiece(), PackageArchive.Manifest, bytes =>
    {
        JsonObject manifest = JsonNode.Parse(bytes)!.AsObject();
        change(manifest);
        return Encoding.UTF8.GetBytes(manifest.ToJsonString());
    });

    private static PackageException Refused(Stream package) => Assert.Throws<PackageException>(() => PackageReader.Open(package));

    [Fact]
    public void A_package_gives_back_the_piece_its_files_and_who_signed_the_marks()
    {
        using PackageReader package = PackageReader.Open(OnePiece());

        Assert.Equal(("Ирина Смирнова", null, "1.39"), (package.Manifest.Header.Signature, package.Manifest.Header.Playlist, package.Manifest.Header.App));
        PackagedPiece row = Assert.Single(package.Manifest.Pieces);
        Assert.Equal((true, true, 2), (row.HasNotes, row.Marks, row.Files.Count));
        Project piece = package.Piece(0);
        Assert.Equal(Piece().Source, piece.Source);
        Assert.Equal(row.Files, piece.Originals.Select(static original => original.Sha256));

        var pdf = new MemoryStream();
        package.CopyFile(row.Files[0], pdf);
        Assert.Equal(OriginalOperationsTests.s_pdf, pdf.ToArray());
        var sound = new MemoryStream();
        long told = 0;
        package.CopyFile(row.Files[1], sound, bytes => told += bytes);
        Assert.Equal(s_sound, sound.ToArray());
        Assert.Equal(s_sound.Length, told);
    }

    [Fact]
    public void A_signature_without_marks_does_not_go()
    {
        using PackageReader package = PackageReader.Open(OnePiece(marks: false));

        Assert.Null(package.Manifest.Header.Signature);
        Assert.False(package.Manifest.Pieces[0].Marks);
    }

    [Fact]
    public void A_playlist_keeps_its_order_and_a_file_two_pieces_share_goes_once()
    {
        using PackageReader package = PackageReader.Open(Written(Header() with { Playlist = "Концерт 22 марта" }, static writer =>
        {
            writer.Add(Piece("p_second"), s_files, marks: false);
            writer.Add(Piece("p_first"), s_files, marks: false);
        }));

        Assert.Equal("Концерт 22 марта", package.Manifest.Header.Playlist);
        Assert.Equal(["p_second", "p_first"], [package.Piece(0).Id, package.Piece(1).Id]);
        Assert.Equal([OriginalKind.Pdf, OriginalKind.Audio], package.Manifest.Files.Select(static file => file.Kind));
    }

    [Fact]
    public void The_same_pieces_give_the_same_bytes() => Assert.Equal(OnePiece().ToArray(), OnePiece().ToArray());

    [Fact]
    public void To_my_own_iPad_a_piece_goes_whole_and_unsigned()
    {
        Project project = Piece() with { Metadata = new PieceMetadata(null, null, ["экзамен"], null) };
        using PackageReader package = PackageReader.Open(Written(Header(PackageFor.Self), writer => writer.Add(project, s_files, marks: false)));

        Project piece = package.Piece(0);

        Assert.Null(package.Manifest.Header.Signature);
        Assert.Equal(["экзамен"], piece.Metadata.Tags);
        Assert.Equal(project.DocumentMarks, piece.DocumentMarks);
    }

    /// <summary>The list says the newest version among its pieces, so that an older build refuses it before it reads one.</summary>
    [Fact]
    public void A_package_says_the_newest_version_among_its_pieces()
    {
        Project layered = Piece("p_2") with { Received = [ReceivedMarksTests.Layer(notes: Piece().NotesId)] };
        int Version(params Project[] pieces)
        {
            using PackageReader package = PackageReader.Open(Written(Header(PackageFor.Self), writer => Array.ForEach(pieces, piece => writer.Add(piece, s_files, marks: true))));
            return package.Manifest.PieceVersion;
        }

        Assert.Equal((28, 29), (Version(Piece()), Version(layered, Piece())));
    }

    [Fact]
    public void My_files_can_go_without_their_pieces_only_to_my_own_iPad()
    {
        using PackageReader package = PackageReader.Open(Written(Header(PackageFor.Self), static writer => writer.AddFiles(Piece(), s_files)));

        Assert.Empty(package.Manifest.Pieces);
        Assert.Equal(2, package.Manifest.Files.Count);
        Assert.Throws<InvalidOperationException>(static () => Written(Header(), static writer => writer.AddFiles(Piece(), s_files)));
    }

    [Theory]
    [InlineData(PieceOriginal.DocumentId)]
    [InlineData("src_photos")]
    public void A_piece_without_notes_goes_with_only_photos(string id)
    {
        Project piece = Project.CreateDocument("p_1", "Ноктюрн.pdf", OriginalOperationsTests.s_pdf, s_now);
        byte[] photos = [.. OriginalOperationsTests.s_pdf, (byte)'\n'];
        piece = id == PieceOriginal.DocumentId
            ? piece.WithOriginal(piece.FindOriginal(id)! with { Kind = OriginalKind.Images })
            : piece.AddOriginal(new PieceOriginal(id, OriginalKind.Images, "Фото.pdf", OriginalKept.File, s_now), photos);

        using PackageReader package = PackageReader.Open(Written(Header(), writer => writer.Add(piece, new HashSet<string> { id }, marks: false)));

        PieceOriginal sent = Assert.Single(package.Piece(0).Originals);
        Assert.Equal((PieceOriginal.DocumentId, OriginalKind.Images), (sent.Id, sent.Kind));
    }

    [Fact]
    public void A_piece_that_is_only_its_pdf_does_not_go_without_it()
    {
        Project pdf = Project.CreateDocument("p_1", "Ноктюрн.pdf", OriginalOperationsTests.s_pdf, s_now);

        Assert.Throws<ArgumentException>(() => Written(Header(), writer => writer.Add(pdf, new HashSet<string>(), marks: true)));
        using PackageReader package = PackageReader.Open(Written(Header(), writer => writer.Add(pdf, s_files, marks: true)));
        Assert.False(package.Piece(0).HasNotes);
    }

    [Fact]
    public void A_piece_a_later_version_saved_does_not_go()
    {
        Project later = ProjectFile.Read(GoldenFiles.OfTheNextVersion());

        Assert.Throws<InvalidOperationException>(() => Written(Header(), writer => writer.Add(later, s_files, marks: false)));
    }

    [Fact]
    public void Writing_stops_when_the_musician_cancels()
    {
        using var stop = new CancellationTokenSource();
        using var writer = new PackageWriter(new MemoryStream(), Header(), Sound, _ => stop.Cancel(), stop.Token);

        Assert.Throws<OperationCanceledException>(() => writer.Add(Piece(), s_files, marks: false));
    }

    [Fact]
    public void Another_file_is_told_by_its_content_not_its_name()
    {
        Assert.True(PackageArchive.IsPackage(OnePiece().ToArray().AsSpan(0, 100)));
        Assert.Equal(PackageFailure.NotAPackage, Refused(new MemoryStream(OriginalOperationsTests.s_pdf)).Failure);
        Assert.Equal(PackageFailure.NotAPackage, Refused(new MemoryStream()).Failure);

        var mxl = new MemoryStream();
        using (var archive = new ZipArchive(mxl, ZipArchiveMode.Create, leaveOpen: true))
        {
            archive.CreateEntry("META-INF/container.xml");
        }

        mxl.Position = 0;
        Assert.Equal(PackageFailure.NotAPackage, Refused(mxl).Failure);
    }

    [Theory]
    [InlineData(0.01)]
    [InlineData(0.5)]
    [InlineData(0.999)]
    public void A_package_received_in_part_is_damaged(double part)
    {
        byte[] whole = OnePiece().ToArray();

        Assert.Equal(PackageFailure.Damaged, Refused(new MemoryStream(whole[..(int)(whole.Length * part)])).Failure);
    }

    [Fact]
    public void A_package_that_lacks_a_file_or_a_piece_is_damaged_before_anything_is_added()
    {
        Assert.Equal(PackageFailure.Damaged, Refused(Changed(OnePiece(), "files/2", static _ => null)).Failure);
        Assert.Equal(PackageFailure.Damaged, Refused(Changed(OnePiece(), "pieces/1.json", static _ => null)).Failure);
        Assert.Equal(PackageFailure.Damaged, Refused(Changed(OnePiece(), "files/2", static bytes => bytes[1..])).Failure);
        Assert.Equal(PackageFailure.Damaged, Refused(Manifest(static manifest => manifest["files"]!.AsArray().RemoveAt(0))).Failure);
    }

    [Fact]
    public void A_file_changed_on_its_way_is_damaged()
    {
        using PackageReader package = PackageReader.Open(Changed(OnePiece(), "files/2", static bytes => [.. bytes[..^1], (byte)(bytes[^1] ^ 1)]));

        Assert.Equal(PackageFailure.Damaged, Assert.Throws<PackageException>(() => package.CopyFile(package.Manifest.Files[1].Sha256, Stream.Null)).Failure);
    }

    [Theory]
    [InlineData("pieces/1.json")]
    [InlineData(PackageArchive.Manifest)]
    public void A_piece_or_list_changed_on_its_way_is_damaged(string name)
    {
        byte[] whole = OnePiece().ToArray();
        (int start, int length) = Packed(whole, name);

        string sent = Opened(whole)!;
        int refused = 0;
        // A bit no byte of the text depends on may change; any other changes the piece without breaking the archive, or breaks it.
        for (int at = start; at < start + length; at += Math.Max(1, length / 60))
        {
            byte[] changed = [.. whole];
            changed[at] ^= 1;
            string? opened = Opened(changed);
            Assert.True(opened is null || opened == sent, $"{name} opened with other content, byte {at}");
            refused += opened is null ? 1 : 0;
        }

        Assert.InRange(refused, 40, int.MaxValue);
    }

    /// <summary>All a package says, its list and its piece; null when it is refused as damaged.</summary>
    private static string? Opened(byte[] package)
    {
        try
        {
            using PackageReader reader = PackageReader.Open(new MemoryStream(package));
            return Encoding.UTF8.GetString([.. PackageManifestFile.Write(reader.Manifest), .. ProjectFile.Write(reader.Piece(0))]);
        }
        catch (PackageException refused) when (refused.Failure == PackageFailure.Damaged)
        {
            return null;
        }
    }

    /// <summary>Where the packed bytes of an entry lie in the archive.</summary>
    private static (int Start, int Length) Packed(byte[] package, string name)
    {
        using var archive = new ZipArchive(new MemoryStream(package));
        int header = package.AsSpan().IndexOf(Encoding.ASCII.GetBytes(name)) - 30;
        int extra = BitConverter.ToUInt16(package, header + 28);
        return (header + 30 + name.Length + extra, (int)archive.GetEntry(name)!.CompressedLength);
    }

    [Fact]
    public void Every_original_the_project_file_holds_is_taken_from_it()
    {
        Project project = Project.Create("p_1", "Étude.musicxml", OriginalOperationsTests.ScannedPdf().Source, s_now);
        Assert.Equal(PieceOriginal.SourceFileId, Assert.Single(project.Originals).Id);
        var file = new MemoryStream();
        using (var writer = new PackageWriter(file, Header(PackageFor.Self), static (_, original) => throw new InvalidOperationException(original.Id)))
        {
            writer.Add(project, new HashSet<string> { PieceOriginal.SourceFileId }, marks: false);
            writer.Finish();
        }

        file.Position = 0;
        using PackageReader package = PackageReader.Open(file);
        Assert.Equal(PieceOriginal.Fingerprint(project.Source), Assert.Single(package.Manifest.Files).Sha256);
    }

    [Theory]
    [InlineData("minReader", PackageManifestFile.Version + 1)]
    [InlineData("pieceVersion", ProjectFile.Newest + 1)]
    public void A_package_of_a_later_version_says_which(string field, int version)
    {
        PackageException refused = Refused(Manifest(manifest =>
        {
            manifest["app"] = "1.45";
            manifest[field] = version;
        }));

        Assert.Equal((PackageFailure.Newer, "1.45"), (refused.Failure, refused.App));
    }

    [Fact]
    public void What_never_goes_does_not_come_in_from_a_package_someone_else_wrote()
    {
        using PackageReader package = PackageReader.Open(Changed(OnePiece(), "pieces/1.json", static _ => ProjectFile.Write(Piece() with { Metadata = new PieceMetadata(null, null, ["чужой тег"], null) })));

        Assert.Empty(package.Piece(0).Metadata.Tags);
    }

    [Fact]
    public void A_note_no_piano_plays_in_a_package_someone_else_wrote_is_damage()
    {
        using PackageReader package = PackageReader.Open(Changed(OnePiece(), "pieces/1.json", static _ => ProjectFile.Write(SharedPieceTests.WithBarTaken(velocity: 200))));

        Assert.Equal(PackageFailure.Damaged, Assert.Throws<PackageException>(() => package.Piece(0)).Failure);
    }

    /// <summary>A package the first version wrote opens in every later one.</summary>
    [Fact]
    public void A_package_of_version_1_opens()
    {
        using FileStream file = File.OpenRead(Path.Combine(AppContext.BaseDirectory, "Golden", "v1-worked.package"));
        using PackageReader package = PackageReader.Open(file);

        Assert.Equal("Ирина Смирнова", package.Manifest.Header.Signature);
        Assert.Equal("Coda", Assert.Single(package.Piece(0).DocumentMarks.Bookmarks).Name);
        package.CopyFile(package.Manifest.Files[1].Sha256, Stream.Null);
    }
}