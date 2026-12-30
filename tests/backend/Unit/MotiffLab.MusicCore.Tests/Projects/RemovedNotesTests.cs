using System.Text;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Performance.ReadingCarryTests;
using static MotiffLab.MusicCore.Tests.Projects.OriginalOperationsTests;

namespace MotiffLab.MusicCore.Tests.Projects;

/// <summary>
/// The notes of a piece removed while its PDF stays (#1435), brought back, and read again: <see cref="NotesRemoval"/>. The two
/// devices are <see cref="RemovedNotesMergeTests"/>.
/// </summary>
public class RemovedNotesTests
{
    private const long Bar = 720;

    internal static readonly DateTimeOffset s_removed = s_now.AddHours(1);

    /// <summary>A PDF with its notes read, and the musician's phrases with a name, a bookmark, a finger and a margin note on them.</summary>
    internal static Project Worked()
    {
        Project project = ScannedPdf();
        string note = PieceImporter.Import(project.FileName, project.Source).Piece!.Notes[4].Id;
        return project with
        {
            Phrases = OwnPhrases.Of([Span(0, 2), Span(2, 4)], [], [new PhraseName(new Tick(0), "Тема")], [], null),
            Bookmarks = [new Bookmark("b_1", "Начало", BookmarkCategory.PractiseId, Span(1, 2), FromPhrase: false, s_now)],
            Marks = Marks.Empty.AddNote(new MarginNote("mn_1", Span(1, 2), "Тише", s_now)) with { Fingering = [new Fingering(note, 3)] },
        };
    }

    /// <summary>Bars of 4/4, from 1, both ends included.</summary>
    private static TickSpan Bars(int first, int last) => TickSpan.FromBounds(new Tick((first - 1) * 1920), new Tick(last * 1920));

    /// <summary>Bars of the scanned page, 3/8, from its start.</summary>
    internal static TickSpan Span(int from, int to) => TickSpan.FromBounds(new Tick(from * Bar), new Tick(to * Bar));

    [Fact]
    public void The_notes_go_the_pdf_and_the_musicians_work_stay_and_all_comes_back_as_it_was()
    {
        Project project = RoundTrip(Worked());

        Project removed = RoundTrip(project.RemoveNotes(project.NotesId, s_removed));

        Assert.False(removed.HasNotes);
        Assert.Equal(project.Document, removed.Document);
        Assert.Equal(project.DocumentMarks, removed.DocumentMarks);
        Assert.Equal("Nocturne.pdf", removed.FileName);
        Assert.Equal((project.Phrases, project.Bookmarks[0]), (removed.Phrases, removed.Bookmarks[0]));
        Assert.True(removed.Marks.IsEmpty);
        Assert.Empty(removed.Sources.Notes);
        Assert.Equal((project.NotesId, s_removed, true), (removed.WaitedFor()!.Notes.Id, removed.WaitedFor()!.At, removed.WaitedFor()!.HoldsWork));
        Assert.Equal(ProjectFile.Write(project), ProjectFile.Write(removed.WithNotesBack(project.NotesId)));
        Assert.Throws<KeyNotFoundException>(() => project.WithNotesBack(project.NotesId));
    }

    /// <summary>The pieces of earlier versions with a PDF beside their notes lose nothing of the musician's by the removal and the way back.</summary>
    [Fact]
    public void The_notes_of_every_earlier_versions_piece_go_and_come_back_as_they_were()
    {
        int pieces = 0;
        foreach (string file in Directory.EnumerateFiles(Path.Combine(AppContext.BaseDirectory, "Golden"), "v*.motiff.json").Order(StringComparer.Ordinal))
        {
            if (Opened(file) is not { HasNotes: true, Document: not null, TakesBars: false } project)
            {
                continue;
            }

            project = RoundTrip(project);
            Project removed = RoundTrip(project.RemoveNotes(project.NotesId, s_removed));
            Assert.Equal((project.Phrases, project.Bookmarks.Count), (removed.Phrases, removed.Bookmarks.Count));
            Assert.Equal(GoldenFiles.Text(ProjectFile.Write(project)), GoldenFiles.Text(ProjectFile.Write(removed.WithNotesBack(project.NotesId))));
            pieces++;
        }

        Assert.True(pieces > 5, $"{pieces} pieces");

        // A later build's file does not open, or is only shown.
        static Project? Opened(string file)
        {
            try
            {
                return ProjectFile.Read(File.ReadAllBytes(file));
            }
            catch (ProjectFileException)
            {
                return null;
            }
        }
    }

    [Fact]
    public void Notes_that_are_all_the_piece_has_are_not_removed()
    {
        Project project = ProjectFileTests.Worked();

        Assert.Throws<InvalidOperationException>(() => project.RemoveNotes(project.NotesId, s_removed));
        Assert.Throws<KeyNotFoundException>(() => project.RemoveNotes("n_7", s_removed));
    }

    [Fact]
    public void Other_notes_removed_come_back_with_what_was_made_on_them()
    {
        Project project = RoundTrip(ProjectFileTests.Worked().AddNotes(new OtherNotes("n_2", "minuet.musicxml", Original(), new NotesProvenance(NotesProvenance.Import))).MakeWorking("n_2", out _));
        Assert.NotEmpty(project.Motifs);

        Project removed = RoundTrip(project.RemoveNotes("n_1", s_removed));

        Assert.Empty(removed.Sources.Notes);
        Assert.Null(removed.WaitedFor());
        Assert.Equal(project.Source, removed.Source);
        Assert.Equal(ProjectFile.Write(project), ProjectFile.Write(removed.WithNotesBack("n_1")));
        Assert.Equal("n_3", removed.NextNotesId(IdSource.Numbered));
    }

    [Fact]
    public void A_title_only_the_notes_said_stays_the_pieces()
    {
        Project project = Project.Create("p_1", "scan7.musicxml", Original(), s_now).WithDocument(s_pdf, Pages(Original()));
        PieceDetails details = project.Details;
        Assert.NotEqual("scan7", details.Title.Value);

        Project removed = RoundTrip(project.RemoveNotes(project.NotesId, s_removed));

        // Said by the notes still, and never written down as the musician's own.
        Assert.Equal((details.Title, details.Composer), (removed.Details.Title, removed.Details.Composer));
        Assert.Equal(project.Metadata, removed.Metadata);
        Assert.Equal(details.Title, removed.ReadAgain(Read(removed, Scanned())).Project.Details.Title);
        Assert.Equal(ProjectFile.Write(RoundTrip(project)), ProjectFile.Write(removed.WithNotesBack(project.NotesId)));

        // Other notes removed later say their own title, not the piece's.
        byte[] another = Encoding.UTF8.GetBytes(Encoding.UTF8.GetString(Original()).Replace(details.Title.Value, "Another", StringComparison.Ordinal));
        Project both = removed.AddNotes(new OtherNotes("n_2", "another.musicxml", another, new NotesProvenance(NotesProvenance.Import))).RemoveNotes("n_2", s_removed.AddHours(1));
        Assert.Equal(details.Title, both.Details.Title);
    }

    [Fact]
    public void The_pdf_of_a_piece_without_its_notes_stays_even_beside_other_notes()
    {
        Project removed = Worked().AddNotes(new OtherNotes("n_2", "minuet.musicxml", Original(), new NotesProvenance(NotesProvenance.Import))).RemoveNotes("n_1", s_removed);

        Assert.Throws<InvalidOperationException>(() => removed.RemoveOriginal(PieceOriginal.DocumentId, s_removed));
    }

    [Fact]
    public void Notes_read_again_take_the_phrases_their_names_and_the_fingers_on_the_same_bars()
    {
        Project project = Worked();
        Project removed = project.RemoveNotes(project.NotesId, s_removed);

        NotesReadAgain again = removed.ReadAgain(Read(removed, project.Source));

        Assert.Equal(("n_2", project.Phrases), (again.Project.NotesId, again.Project.Phrases));
        Assert.Equal(project.Marks, again.Project.Marks);
        Assert.Equal(again.Bars!.Value.Before, again.Bars.Value.Now);
        Assert.True(again.Project.Edits.IsEmpty);
        RemovedNotes kept = Assert.Single(RoundTrip(again.Project).Sources.RemovedNotes);
        Assert.Equal(("n_1", s_removed, false), (kept.Notes.Id, kept.At, kept.HoldsWork));
        Assert.Equal(project.Edits, kept.Notes.Edits);
        // Brought back now, they are other notes beside those read since.
        Assert.Equal("n_1", Assert.Single(again.Project.WithNotesBack("n_1").Sources.Notes).Id);
    }

    [Fact]
    public void Notes_read_with_another_number_of_bars_take_the_phrases_with_their_music_and_say_so()
    {
        const string Kept = "E4 F4 G4 A4 | B4 C5 D5 E5 | G5 E5 C5 A4";
        byte[] whole = ReadingXml("C4 D4 C4 D4 | " + Kept), shorter = ReadingXml(Kept);
        Project project = Project.CreateDocument("p_1", "a.pdf", s_pdf, s_now).Recognised(whole, "homr", Pages(whole)) with
        {
            Phrases = OwnPhrases.Of([Bars(2, 3)], [], [new PhraseName(Bars(2, 3).Onset, "Ответ")], [], null),
        };

        Project removed = project.RemoveNotes("n_1", s_removed);
        NotesReadAgain again = removed.ReadAgain(Read(removed, shorter));

        Assert.Equal((4, 3), again.Bars);
        Assert.Equal(OwnPhrases.Of([Bars(1, 2)], [], [new PhraseName(new Tick(0), "Ответ")], [], null), again.Project.Phrases);
    }

    [Fact]
    public void Other_notes_made_working_where_the_working_ones_were_removed_take_the_work()
    {
        Project project = Worked();
        Project two = project.AddNotes(Read(project, project.Source));

        Project made = two.RemoveNotes("n_1", s_removed).MakeWorking("n_2", out FollowedWork? followed);

        Assert.NotNull(followed);
        Assert.Equal(("n_2", project.Phrases), (made.NotesId, made.Phrases));
        Assert.Empty(made.Sources.Notes);
        Assert.Equal("n_1", Assert.Single(made.Sources.RemovedNotes).Notes.Id);
    }

    internal static OtherNotes Read(Project project, byte[] musicXml) => new(project.NextNotesId(IdSource.Numbered), "Nocturne.musicxml", musicXml, new NotesProvenance(NotesProvenance.PdfRecognition)
    {
        From = [new ProvenanceSource(PieceOriginal.DocumentId)],
        Engine = "homr 0.8.0",
        At = s_removed.AddHours(1),
    })
    {
        Scan = ScanOrigin.Read("homr 0.8.0") with { From = PieceOriginal.DocumentId, At = s_removed.AddHours(1) },
        Pages = Pages(musicXml),
    };
}