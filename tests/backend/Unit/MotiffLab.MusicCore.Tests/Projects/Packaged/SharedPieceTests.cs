using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Packaged;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Projects.Packaged;

/// <summary>What of a piece goes to another musician (decision record 0051, section 3).</summary>
public class SharedPieceTests
{
    private static readonly DateTimeOffset s_sent = new(2027, 1, 12, 9, 0, 0, TimeSpan.Zero);

    private static readonly IReadOnlySet<string> s_none = new HashSet<string>();

    /// <summary>What a copy without marks may hold in its workspace; the lists the file always writes are empty in it.</summary>
    private static readonly string[] s_music = ["working", "metadata", "partOf", "tempo", "assembly"];

    public static TheoryData<string> EveryKindOfPiece() =>
        // "future" holds what a later build would write; such a piece is not copied (PackageWriter.Add).
        [.. Directory.GetFiles(Path.Combine(AppContext.BaseDirectory, "Golden"), $"v{ProjectFile.Version}-*.motiff.json").Select(static file => Path.GetFileName(file)).Where(static name => !name.Contains("future", StringComparison.Ordinal))];

    private static Project Golden(string name) => ProjectFile.Read(File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Golden", name)));

    private static HashSet<string> AllOf(Project project) => [.. project.Originals.Select(static original => original.Id)];

    private static JsonObject Written(Project project) => JsonNode.Parse(ProjectFile.Write(project))!.AsObject();

    /// <summary>The piece with something of each kind the musician makes.</summary>
    private static Project Worked() => OriginalOperationsTests.ScannedPdf() with
    {
        Phrases = OwnPhrases.Of([new TickSpan(new Tick(0), 960)], [], [], [], new Tick(0), false),
        Bookmarks = [new Bookmark("b_1", "Начало", BookmarkCategory.PractiseId, new TickSpan(new Tick(0), 960), false, s_sent)],
        Marks = Marks.Empty.AddNote(new MarginNote("n_0001", new TickSpan(new Tick(0), 960), "не спешить", s_sent)),
        Labels = [new PlaceLabel(new TickSpan(new Tick(0), 960), "трель", s_sent)],
        Metadata = new PieceMetadata("Ноктюрн", "Шопен", ["экзамен"], null),
    };

    [Theory]
    [MemberData(nameof(EveryKindOfPiece))]
    public void Without_marks_only_the_music_of_any_piece_goes(string name)
    {
        Project project = Golden(name);

        JsonObject sent = Written(SharedPiece.Of(project, AllOf(project), marks: false, s_sent));

        foreach ((string field, JsonNode? value) in sent["workspace"]!.AsObject().Where(static field => !s_music.Contains(field.Key)))
        {
            Assert.True(IsNothing(field, value), $"{field} went: {value!.ToJsonString()}");
        }

        Assert.True(sent["notes"]!.AsArray().Count <= 1 + project.Performances.Count(static version => version.Taken.Count > 0));
        Assert.DoesNotContain(sent["originals"]!.AsArray(), static original => original!["marks"] is not null || original["segments"] is not null || original["sound"] is not null
            || original["folder"] is not null || original["held"] is JsonArray { Count: > 0 } || original["data"] is not null);
    }

    [Theory]
    [MemberData(nameof(EveryKindOfPiece))]
    public void With_marks_any_piece_reads_back_as_it_was_sent_and_cleaning_it_again_changes_nothing(string name)
    {
        Project project = Golden(name);

        byte[] sent = ProjectFile.Write(SharedPiece.Of(project, project.HasNotes ? s_none : AllOf(project), marks: true, s_sent));
        Project received = ProjectFile.Read(sent);

        Assert.Equal(sent, ProjectFile.Write(received));
        Assert.Equal(sent, ProjectFile.Write(SharedPiece.Received(received, marks: true, s_sent)));
    }

    [Fact]
    public void The_notes_go_with_the_corrections_the_sender_sees()
    {
        Project project = Worked();

        Assert.Equal(project.Edits.Edits, SharedPiece.Of(project, s_none, marks: false, s_sent).Edits.Edits);
        Assert.True(SharedPiece.Of(project with { EditsOff = true }, s_none, marks: false, s_sent).Edits.IsEmpty);
    }

    [Fact]
    public void The_five_kinds_of_marks_go_together_and_nothing_else_of_the_senders_work()
    {
        Project project = Worked();

        Project sent = SharedPiece.Of(project, AllOf(project), marks: true, s_sent);

        Assert.Equal(project.Marks, sent.Marks);
        Assert.Equal(project.Bookmarks, sent.Bookmarks);
        Assert.Equal(project.DocumentMarks, sent.DocumentMarks);
        Assert.Equal(project.Phrases.Spans, sent.Phrases.Spans);
        Assert.Null(sent.Phrases.Remembered);
        Assert.Empty(sent.Labels);
        Assert.Equal(("Ноктюрн", "Шопен", 0), (sent.Details.Title.Value, sent.Details.Composer?.Value, sent.Details.Tags.Count));
    }

    [Fact]
    public void A_pdf_that_stays_home_is_a_removed_original_that_the_same_file_brings_back_with_the_marks()
    {
        Project sent = SharedPiece.Of(Worked(), s_none, marks: true, s_sent);

        Assert.Null(sent.FindOriginal(PieceOriginal.DocumentId));
        Assert.Equal(PieceOriginal.DocumentId, Assert.Single(sent.WorkingProvenance.From).Original);

        Project found = sent.AddOriginal(new PieceOriginal(PieceOriginal.DocumentId, OriginalKind.Pdf, "другое имя.pdf", OriginalKept.File, s_sent), OriginalOperationsTests.s_pdf, OriginalOperationsTests.Pages(sent.Source));
        Assert.Equal("Coda", Assert.Single(found.DocumentMarks.Bookmarks).Name);
    }

    /// <summary>The piece with bar 1 taken from a recording of the sender's, a finger on the note taken.</summary>
    internal static Project WithBarTaken(int velocity = 70)
    {
        Project project = Worked();
        string printed = OpenedProject.Open(project).Notes[0].Id;
        var taken = new TakenNote("perf-perf_1-n1", new Pitch(61), new TickSpan(new Tick(0), 240), velocity, 0, Hand.Right);
        var performance = new SavedPerformance("perf_1", "Моя запись", PerformanceSource.Recording, PieceOriginalTests.Midi(), 0, [])
        {
            Taken = [new TakenBar(1, [printed], [taken])],
        };
        return project with { Performances = [performance], Marks = project.Marks with { Fingering = [new Fingering(taken.Id, 3)] } };
    }

    private static IEnumerable<string> Heard(Project project) =>
        OpenedProject.Open(project).Notes.Select(static note => $"{note.Span} {note.Pitch} {note.Velocity} {note.Track} {note.Hand?.Value}").Order(StringComparer.Ordinal);

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void Bars_taken_from_a_recording_go_as_corrections_and_the_recording_itself_stays_home(bool removed)
    {
        Project project = WithBarTaken();
        project = removed ? project.RemoveOriginal("perf_1", s_sent) : project;

        Project sent = OriginalOperationsTests.RoundTrip(SharedPiece.Of(project, s_none, marks: true, s_sent));

        Assert.Equal(Heard(project), Heard(sent));
        Assert.Empty(sent.Performances);
        Assert.DoesNotContain(sent.Originals, static original => original.Id == "perf_1");
        Note taken = OpenedProject.Open(sent).Notes.Single(static note => note.Pitch.MidiNumber == 61 && note.Span.Duration == 240);
        Assert.False(PerformanceTake.IsTaken(taken.Id));
        Assert.Equal(3, sent.Marks.Fingering.Single(finger => finger.NoteId == taken.Id).Finger);
    }

    [Fact]
    public void A_piece_without_notes_sent_with_only_its_second_pdf_is_that_pdf_there()
    {
        Project project = Project.CreateDocument("p_1", "Ноктюрн.pdf", OriginalOperationsTests.s_pdf, s_sent) with { DocumentMarks = Worked().DocumentMarks };
        byte[] second = [.. OriginalOperationsTests.s_pdf, (byte)'\n'];
        project = project.AddOriginal(new PieceOriginal("src_pdf_2", OriginalKind.Pdf, "Хенле.pdf", OriginalKept.File, s_sent), second);

        Project sent = OriginalOperationsTests.RoundTrip(SharedPiece.Of(project, new HashSet<string> { "src_pdf_2" }, marks: true, s_sent));

        PieceOriginal pdf = Assert.Single(sent.Originals);
        Assert.Equal((PieceOriginal.DocumentId, PieceOriginal.Fingerprint(second)), (pdf.Id, pdf.Sha256));
        Assert.True(sent.DocumentMarks.IsEmpty);
        RemovedOriginal home = Assert.Single(sent.Sources.Removed);
        Assert.Equal(("src_pdf_2", "Ноктюрн.pdf", "Coda"), (home.Original.Id, home.Original.FileName, home.Marks.Bookmarks[0].Name));
    }

    [Theory]
    [InlineData("src_book", PieceOriginal.DocumentId)]
    [InlineData(PieceOriginal.DocumentId, "src_book")]
    public void A_part_of_a_book_is_on_the_books_pages_whichever_file_goes(string was, string sentUnder)
    {
        byte[] book = [.. OriginalOperationsTests.s_pdf, (byte)'\n'];
        Project project = Project.CreateDocument("p_1", "Ноктюрн.pdf", OriginalOperationsTests.s_pdf, s_sent)
            .AddOriginal(new PieceOriginal("src_book", OriginalKind.Pdf, "Сборник.pdf", OriginalKept.File, s_sent), book) with
        { PartOf = PartOf.OnPages(was, 3, 5) };

        Project sent = OriginalOperationsTests.RoundTrip(SharedPiece.Of(project, new HashSet<string> { "src_book" }, marks: false, s_sent));

        Assert.Equal(PartOf.OnPages(sentUnder, 3, 5), sent.PartOf);
    }

    [Fact]
    public void A_piece_without_notes_sent_with_only_its_recording_opens_there()
    {
        Project project = Project.CreateDocument("p_1", "Ноктюрн.pdf", OriginalOperationsTests.s_pdf, s_sent)
            .WithOriginal(new PieceOriginal(PieceOriginal.RecordingId, OriginalKind.Audio, "Концерт.m4a", OriginalKept.Device, s_sent));

        Project sent = OriginalOperationsTests.RoundTrip(SharedPiece.Of(project, new HashSet<string> { PieceOriginal.RecordingId }, marks: false, s_sent));

        Assert.Equal(PieceOriginal.RecordingId, Assert.Single(sent.Originals).Id);
    }

    private static bool IsNothing(string field, JsonNode? value) => value switch
    {
        null => true,
        JsonArray list => list.Count == 0,
        JsonObject fields when field == "bookmarks" => fields["items"] is JsonArray { Count: 0 } && fields["categories"]!.AsArray().All(static category => category!["name"] is null),
        JsonObject fields => fields.All(static each => IsNothing(each.Key, each.Value)),
        _ => false,
    };
}