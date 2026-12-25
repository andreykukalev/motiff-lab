using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>The one observation of a piece's first opening (brief 4.7.11; #1131): the beginning that comes back, or nothing.</summary>
public class BeginningFacadeTests
{
    private const string Phrase = "60 62 64 65 67 65 64 62";
    private const string Other = "72 71 72 74 72 71 69 67";

    /// <summary>Two bars of eighth notes in 2/4 to each of the <paramref name="places"/>.</summary>
    private static Note[] Notes(Provenance provenance, params string[] places) => [.. string.Join(' ', places).Split(' ').Select((pitch, index) => new Note
    {
        Id = $"n_{index:D3}",
        Pitch = new Pitch(int.Parse(pitch, CultureInfo.InvariantCulture)),
        Span = TickSpan.FromBounds(new Tick(index * 240L), new Tick((index + 1) * 240L)),
        Velocity = 80,
        Track = 0,
        Attribution = new Attribution(provenance, 1),
    })];

    private static readonly MeterMap s_meter = new([new MeterChange(Tick.Zero, new TimeSignature(2, 4))]);

    private static MotifFact? Beginning(params string[] places) => BeginningReturn.Of(Notes(Provenance.Imported, places), s_meter, NoteDoubt.None, Words.Russian);

    private static string[] Bars(MotifFact? fact) => [.. (fact?.Places ?? []).Select(static place => place.Label)];

    private static MusicCoreFacade FurElise()
    {
        var facade = new MusicCoreFacade();
        facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), """{"language": "ru"}""");
        return facade;
    }

    private static JsonElement Said(MusicCoreFacade facade) => FacadeCalls.Call(facade, "beginning").GetProperty("beginning");

    [Fact]
    public void A_piece_never_opened_says_that_its_beginning_comes_back_and_where()
    {
        JsonElement fact = Said(FurElise());

        Assert.Equal("Начало, похоже, ещё вернётся.", fact.GetProperty("text").GetString());
        Assert.Equal("inferred", fact.GetProperty("certainty").GetString());
        Assert.Equal(["такты 0–4", "такты 15–19"], fact.GetProperty("places").EnumerateArray().Take(2).Select(static place => place.GetProperty("label").GetString()));
    }

    [Theory]
    [InlineData("resume.save", """{"now": "2026-12-24T10:00:00Z"}""")]
    [InlineData("bookmark.add", """{"bars": {"first": 1, "last": 2}, "title": "A", "now": "2026-12-24T10:00:00Z"}""")]
    [InlineData("phrases.edit", """{"start": 2880}""")]
    [InlineData("path.step", """{"span": {"onset": 0, "end": 1440}, "door": "listen", "now": "2026-12-24T10:00:00Z"}""")]
    public void A_piece_opened_before_or_worked_at_says_nothing(string call, string request)
    {
        MusicCoreFacade facade = FurElise();
        Assert.Equal(JsonValueKind.Object, Said(facade).ValueKind);

        FacadeCalls.Call(facade, call, request);

        Assert.Equal(JsonValueKind.Null, Said(facade).ValueKind);
    }

    [Fact]
    public void The_beginning_comes_back_only_after_other_music_and_note_for_note()
    {
        Assert.Equal(["такты 1–2", "такты 5–6"], Bars(Beginning(Phrase, Other, Phrase)));
        // Four bars that come back are said whole, not as their first two.
        Assert.Equal(["такты 1–4", "такты 9–12"], Bars(Beginning(Phrase, Other, Other, Other, Phrase, Other)));
        // A figure repeated from the start, a beginning moved to another pitch, and one that never comes back.
        Assert.Null(Beginning(Phrase, Phrase, Other, Other));
        Assert.Null(Beginning(Phrase, Phrase, Phrase));
        Assert.Null(Beginning(Phrase, Phrase, Phrase, Phrase, Phrase, Phrase));
        Assert.Equal(["такты 1–2", "такты 9–10"], Bars(Beginning(Phrase, Phrase, Phrase, Other, Phrase)));
        Assert.Null(Beginning(Phrase, Other, "62 64 66 67 69 67 66 64"));
        Assert.Null(Beginning(Phrase, Other, Other));
        Assert.Null(BeginningReturn.Of([], s_meter, NoteDoubt.None, Words.Russian));
    }

    [Fact]
    public void Marks_on_the_pages_of_its_pdf_are_work_too()
    {
        DateTimeOffset now = new(2026, 12, 24, 10, 0, 0, TimeSpan.Zero);
        Project fresh = Project.CreateDocument("p_1", "a.pdf", "%PDF-1.4"u8.ToArray(), now);

        Assert.True(BeginningAnswer.IsNew(fresh));
        DocumentMarks marked = DocumentMarks.Empty.AddBookmark(1, "Coda", now, IdSource.Numbered);
        Assert.False(BeginningAnswer.IsNew(fresh with { DocumentMarks = marked }));
        // Marks on a second PDF or a photo of the piece, kept by the original.
        Assert.False(BeginningAnswer.IsNew(fresh with { Sources = fresh.Sources with { Marks = new Dictionary<string, DocumentMarks> { ["o_2"] = marked } } }));
    }

    [Fact]
    public void Nothing_is_said_from_recognised_notes_still_to_check()
    {
        Note[] notes = Notes(Provenance.Detected, Phrase, Other, Phrase, Other, Phrase);

        Assert.Equal(["такты 1–2", "такты 9–10"], Bars(BeginningReturn.Of(notes, s_meter, NoteDoubt.Of(notes, s_meter, [5]), Words.Russian)));
        Assert.Null(BeginningReturn.Of(notes, s_meter, NoteDoubt.Of(notes, s_meter, [2]), Words.Russian));
    }
}