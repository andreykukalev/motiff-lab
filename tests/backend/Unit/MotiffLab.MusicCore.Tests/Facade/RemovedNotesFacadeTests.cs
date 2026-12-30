using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;
using static MotiffLab.MusicCore.Tests.Projects.OriginalOperationsTests;
using static MotiffLab.MusicCore.Tests.Projects.RemovedNotesTests;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// «Удалить ноты, оставить PDF» through the facade (#1435): what would go and stay, asked first; the removal, the piece being a
/// PDF from then on; its undo; and the notes read, heard or made main in their place, the work following into them.
/// </summary>
public class RemovedNotesFacadeTests
{
    private const string Now = "2026-12-30T12:00:00Z";

    private static MusicCoreFacade Opened(Project project)
    {
        var facade = new MusicCoreFacade();
        Assert.Equal(1, Json(facade.Open("a.motiff.json", ProjectFile.Write(project), """{"language": "ru"}""")).GetProperty("piece").GetInt32());
        return facade;
    }

    private static Project Saved(MusicCoreFacade facade) => ProjectFile.Read(Encoding.UTF8.GetBytes(facade.Call(1, "project.save")));

    /// <summary>The piece's notes removed in one opening and the piece opened again from what that saved, as the app does.</summary>
    private static MusicCoreFacade Removed(Project project)
    {
        MusicCoreFacade facade = Opened(project);
        Call(facade, "sources.notes.remove", $$"""{"id": "{{project.NotesId}}", "now": "{{Now}}"}""");
        return Opened(Saved(facade));
    }

    private static int Count(JsonElement answer, string list, string count) => answer.GetProperty(list).GetProperty(count).GetInt32();

    [Fact]
    public void What_would_go_and_what_stays_is_told_with_the_pieces_own_counts_and_nothing_changes()
    {
        Project project = Worked();
        MusicCoreFacade facade = Opened(project);

        JsonElement told = Call(facade, "sources.notes.removing", $$"""{"id": "n_1", "now": "{{Now}}"}""");

        Assert.Equal((project.Phrases.Spans.Count, project.DocumentMarks.Ink.Count + project.DocumentMarks.Bookmarks.Count), (Count(told, "stays", "phrases"), Count(told, "stays", "pageMarks")));
        Assert.Equal(project.DocumentPages!.Pages, Count(told, "stays", "pages"));
        Assert.Equal(
            (project.Marks.Fingering.Count, project.Marks.Notes.Count, project.Marks.Ink.Count + project.Marks.Highlights.Count, project.Edits.Edits.Count),
            (Count(told, "goes", "fingers"), Count(told, "goes", "marginNotes"), Count(told, "goes", "drawn"), Count(told, "goes", "corrections")));
        Assert.Equal(project.Drafts.Select(static draft => draft.Name), told.GetProperty("goes").GetProperty("drafts").EnumerateArray().Select(static name => name.GetString()));
        Assert.Equal("n_1", Call(facade, "sources.layers").GetProperty("working").GetString());
        Assert.Equal("badRequest", Error(facade, "sources.notes.removing", """{"id": "n_9"}"""));
    }

    [Fact]
    public void Notes_removed_are_listed_and_what_the_screen_saves_after_does_not_bring_them_back()
    {
        MusicCoreFacade facade = Opened(Worked());
        // A place chosen in the notes goes with them.
        Call(facade, "select", """{"bars": {"first": 1, "last": 1}}""");

        JsonElement layers = Call(facade, "sources.notes.remove", $$"""{"id": "n_1", "now": "{{Now}}"}""");

        Assert.Equal(JsonValueKind.Null, layers.GetProperty("working").ValueKind);
        JsonElement removed = Assert.Single(layers.GetProperty("removedNotes").EnumerateArray());
        Assert.Equal(("n_1", "src_pdf", "2026-12-30T12:00:00.0000000+00:00"), (removed.GetProperty("id").GetString(), removed.GetProperty("original").GetString(), removed.GetProperty("at").GetString()));
        Project saved = Saved(facade);
        Assert.False(saved.HasNotes);
        Assert.Empty(saved.Edits.Edits);
        Assert.Equal(ProjectFile.Write(Worked().RemoveNotes("n_1", saved.Sources.RemovedNotes[0].At) with { LastOpened = saved.LastOpened }), ProjectFile.Write(saved));
    }

    [Fact]
    public void The_piece_opens_as_its_pdf_and_the_undo_there_brings_the_notes_back()
    {
        Project project = Worked();
        MusicCoreFacade facade = Removed(project);
        Assert.Equal("noNotes", Error(facade, "phrases"));

        JsonElement layers = Call(facade, "sources.notes.restore", """{"id": "n_1"}""");

        Assert.Equal("n_1", layers.GetProperty("working").GetString());
        Assert.Empty(layers.GetProperty("removedNotes").EnumerateArray());
        Project back = Saved(facade);
        Assert.Equal((project.Phrases, project.Marks, project.Edits), (back.Phrases, back.Marks, back.Edits));
        Assert.Equal("badRequest", Error(facade, "sources.notes.restore", """{"id": "n_1"}"""));
    }

    [Theory]
    [InlineData("", false)]
    [InlineData(" | C4 C4 C4 C4 | C4 C4 C4 C4", true)]
    public void Notes_read_again_from_the_pdf_take_the_phrases_and_say_when_they_have_other_bars(string more, bool other)
    {
        const string Bars = "E4 F4 G4 A4 | B4 C5 D5 E5 | F5 E5 D5 C5";
        byte[] was = Performance.ReadingCarryTests.ReadingXml(Bars), musicXml = Performance.ReadingCarryTests.ReadingXml(Bars + more);
        ImportedPiece piece = PieceImporter.Import("a.musicxml", was).Piece!;
        Project project = Project.CreateDocument("p_1", "Nocturne.pdf", s_pdf, s_now).Recognised(was, "homr 0.7.0", PageMap.Of(piece, 1), s_now) with
        {
            Phrases = OwnPhrases.Of([TickSpan.FromBounds(new Tick(0), new Tick(3840))], [], [new PhraseName(new Tick(0), "Тема")], [], null),
            Marks = Marks.Empty with { Fingering = [new Fingering(piece.Notes[4].Id, 2)] },
        };
        project = project.AddResumePoint(ResumePoint.Start("r_1", s_now));
        MusicCoreFacade facade = Removed(project);

        JsonElement read = Call(facade, "document.read", JsonSerializer.Serialize(new { musicXml = Convert.ToBase64String(musicXml), engine = "homr 0.8.0", pages = 1, now = Now, language = "ru" }));

        Project again = ProjectFile.Read(Encoding.UTF8.GetBytes(read.GetProperty("file").GetString()!));
        Assert.Equal(("n_2", project.Phrases), (again.NotesId, again.Phrases));
        Assert.Equal(project.Marks.Fingering, again.Marks.Fingering);
        Assert.Equal(project.ResumePoints, again.ResumePoints);
        Assert.Equal("n_1", Assert.Single(again.Sources.RemovedNotes).Notes.Id);
        Assert.Equal(other, read.TryGetProperty("otherBars", out JsonElement counts));
        if (other)
        {
            Assert.Equal((3, 5), (counts.GetProperty("before").GetInt32(), counts.GetProperty("now").GetInt32()));
        }
    }

    [Fact]
    public void Notes_heard_in_the_recording_after_a_removal_are_the_pieces_notes_again()
    {
        Project project = Worked();
        MusicCoreFacade facade = Removed(project);
        Call(facade, "sources.original.add", $$"""{"kind": "audio", "fileName": "Live.m4a", "kept": "device", "now": "{{Now}}"}""");
        ImportedPiece piece = PieceImporter.Import("a.musicxml", project.Source).Piece!;
        string midi = Convert.ToBase64String(global::MotiffLab.MusicCore.Export.MidiExporter.Export(piece.Notes, [], piece.Meter, "heard"));

        JsonElement heard = Call(facade, "sources.notes.hear", $$$"""{"original": "src_rec", "engine": "transkun", "milliseconds": 60000, "parts": [{"index": 0, "midi": "{{{midi}}}"}], "now": "{{{Now}}}"}""");

        Assert.Equal(("n_2", "n_2"), (heard.GetProperty("id").GetString(), heard.GetProperty("working").GetString()));
        Assert.Single(heard.GetProperty("removedNotes").EnumerateArray());
        Assert.Equal(project.Phrases.Spans.Count, Saved(facade).Phrases.Spans.Count);
    }

    [Fact]
    public void Other_notes_are_made_the_pieces_notes_from_its_pdf()
    {
        Project worked = Worked();
        MusicCoreFacade facade = Removed(worked.AddNotes(Read(worked, worked.Source)));

        JsonElement made = Call(facade, "sources.makeWorking", """{"id": "n_2"}""");

        Assert.True(made.GetProperty("project").GetProperty("hasNotes").GetBoolean());
        Project saved = Saved(facade);
        Assert.Equal(("n_2", worked.Phrases), (saved.NotesId, saved.Phrases));
        Assert.Equal("badRequest", Error(facade, "sources.makeWorking", """{"id": "n_9"}"""));
    }

    [Fact]
    public void Drafts_made_only_of_the_notes_removed_are_shown_again_with_them()
    {
        MusicCoreFacade made = Opened(Worked());
        Call(made, "drafts.add", $$"""{"bars": {"first": 1, "last": 1}, "now": "{{Now}}"}""");
        Project project = Saved(made);
        string draft = Assert.Single(project.Drafts).Name;
        Assert.Equal(draft, Assert.Single(Call(made, "sources.notes.removing", $$"""{"id": "n_1", "now": "{{Now}}"}""").GetProperty("goes").GetProperty("drafts").EnumerateArray()).GetString());

        MusicCoreFacade facade = Removed(project);

        Assert.Empty(Call(facade, "sources.layers").GetProperty("drafts").EnumerateArray());
        Assert.Single(Saved(facade).Drafts);
        Assert.Single(Call(facade, "sources.notes.restore", """{"id": "n_1"}""").GetProperty("drafts").EnumerateArray());
    }

    [Fact]
    public void A_recording_removed_comes_back_and_a_source_takes_a_name_and_gives_it_up()
    {
        MusicCoreFacade facade = Opened(Worked());
        Call(facade, "sources.original.add", $$"""{"kind": "audio", "fileName": "Live.m4a", "kept": "device", "now": "{{Now}}"}""");
        static JsonElement Recording(JsonElement layers) => layers.GetProperty("originals").EnumerateArray().Single(each => each.GetProperty("id").GetString() == "src_rec");

        Assert.Equal("removed", Recording(Call(facade, "sources.original.remove", $$"""{"id": "src_rec", "now": "{{Now}}"}""")).GetProperty("state").GetString());
        Assert.NotEqual("removed", Recording(Call(facade, "sources.original.restore", $$"""{"id": "src_rec", "now": "{{Now}}"}""")).GetProperty("state").GetString());
        Assert.Equal("Урок", Recording(Call(facade, "sources.rename", """{"id": "src_rec", "name": "Урок"}""")).GetProperty("shown").GetString());
        Assert.Equal("Live.m4a", Recording(Call(facade, "sources.rename", """{"id": "src_rec", "name": ""}""")).GetProperty("shown").GetString());
        Assert.Equal("badRequest", Error(facade, "sources.original.restore", """{"id": "src_rec"}"""));
    }
}
