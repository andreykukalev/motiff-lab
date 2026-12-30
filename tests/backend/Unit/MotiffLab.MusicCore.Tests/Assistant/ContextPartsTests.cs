using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assistant;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Assistant.Conversation;
using MotiffLab.MusicCore.Assistant.Observations;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Assistant.AssistantScores;
using static MotiffLab.MusicCore.Tests.Assistant.Contexts;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>
/// What a question's context holds (decision record 0045, sections 2 to 4): the parts by layer, given, empty and cut to
/// their limit, and what the tools read for the question.
/// </summary>
public class ContextPartsTests
{
    private static AssistantPiece Worked() => QuestionPlacesTests.Worked();

    private static AssistantPiece With(AssistantPiece piece, Func<Project, Project> change, EditsApplied? edits = null) =>
        new(piece.Piece, edits?.Notes ?? piece.Notes, piece.Check, piece.Words) { Project = change(piece.Project!), Edits = edits };

    private static string State(JsonElement context, string part) => PartOf(context, part).GetProperty("state").GetString()!;

    private static int[] BarsWithNotes(IEnumerable<JsonElement> notes) =>
        [.. notes.Select(static note => int.Parse(note.GetProperty("address").GetString()!.Split('.')[0], System.Globalization.CultureInfo.InvariantCulture)).Distinct().Order()];

    [Fact]
    public void Every_part_describes_itself_and_says_none_where_there_is_none()
    {
        JsonElement context = AssistantContext.OfRange(new AssistantPiece(FurElise(), FurElise().Notes, []), 1, 4);

        Assert.Equal(["notes", "app", "musician"], context.GetProperty("layers").EnumerateObject().Select(static layer => layer.Name));
        JsonElement[] parts = [.. context.GetProperty("layers").EnumerateObject().SelectMany(static layer => layer.Value.EnumerateArray())];
        Assert.Equal(ContextParts.All.Select(static part => part.Name), parts.Select(static part => part.GetProperty("part").GetString()));
        Assert.All(parts, static part => Assert.NotEqual("", part.GetProperty("about").GetString()));
        Assert.All(["question.notes", "draft.notes", "named", "phrases", "sections", "chords", "labels", "bookmarks", "fingers", "corrections", "observations"], part => Assert.Equal("none", State(context, part)));
        Assert.All(["place.notes", "written", "place.facts", "piece.facts"], part => Assert.Equal("given", State(context, part)));
        Assert.Equal(JsonValueKind.Null, context.GetProperty("composer").ValueKind);
    }

    [Fact]
    public void A_place_gives_its_notes_and_those_of_the_places_named_and_no_others()
    {
        JsonElement context = AssistantContext.OfRange(Worked(), 5, 8, "Чем это отличается от 17–20 и такта 7?");

        Assert.Equal([5, 6, 7, 8], BarsWithNotes(Part(context, "place.notes")));
        JsonElement named = Assert.Single(Part(context, "question.notes"));
        Assert.Equal("""{"from":17,"to":20}""", named.GetProperty("bars").GetRawText());
        Assert.Equal([17, 18, 19, 20], BarsWithNotes(named.GetProperty("notes").EnumerateArray()));
    }

    [Fact]
    public void Places_named_beyond_32_bars_go_without_their_notes_and_say_so()
    {
        AssistantPiece piece = Worked();
        JsonElement named = Assert.Single(Part(AssistantContext.OfRange(piece, 5, 8, "Сравни с тактами 9–60"), "question.notes"));

        Assert.True(named.GetProperty("tooLong").GetBoolean());
        Assert.False(named.TryGetProperty("notes", out _));
        Assert.False(Answer(piece, "notes.list", """{"bars": {"from": 9, "to": 12}, "hand": "both"}""").GetProperty("ok").GetBoolean());
    }

    [Fact]
    public void The_whole_piece_gives_facts_and_no_notes_but_those_of_a_place_named()
    {
        JsonElement whole = AssistantContext.OfPiece(Worked());
        Assert.Equal(("none", "none", "none", "given"), (State(whole, "place.notes"), State(whole, "question.notes"), State(whole, "place.facts"), State(whole, "piece.facts")));
        Assert.Equal([9, 10], BarsWithNotes(Assert.Single(Part(AssistantContext.OfPiece(Worked(), "Что в тактах 9–10?"), "question.notes")).GetProperty("notes").EnumerateArray()));
    }

    [Fact]
    public void The_facts_of_the_place_and_of_the_piece_share_no_id()
    {
        AssistantPiece piece = Open(FurElise(), [new CheckFlag(5, CheckSource.Scan, CheckReason.GraceNotes, false)]);
        string[] ids = [.. ContextFacts.Of(AssistantContext.OfRange(piece, 1, 8)).Select(static fact => ContextFacts.Id(fact)!)];

        Assert.Contains("check.5.graceNotes", ids);
        Assert.Contains("key.1", ids);
        Assert.Equal(ids.Length, ids.Distinct().Count());
    }

    [Fact]
    public void The_header_names_the_piece_and_the_place_as_the_musician_does()
    {
        AssistantPiece piece = With(QuestionPlacesTests.Worked(Words.Russian), static project => project with { Metadata = new PieceMetadata("К Элизе", "Бетховен", null, null) });
        TickSpan phrase = piece.OwnPhrases.Phrases[0].Span;

        JsonElement context = AssistantContext.OfQuestion(piece, phrase, AskScope.Selection)!.Value;
        Assert.Equal(("К Элизе", "Бетховен"), (context.GetProperty("title").GetString(), context.GetProperty("composer").GetString()));
        Assert.Equal(("Фраза 1", "Вопрос"), (context.GetProperty("question").GetProperty("own").GetString(), context.GetProperty("question").GetProperty("name").GetString()));

        JsonElement part = AssistantContext.OfQuestion(piece, piece.OwnPhrases.Phrases[0].Parts[1].Span, AskScope.Selection)!.Value.GetProperty("question");
        Assert.Equal(("Часть 1б", "ответ"), (part.GetProperty("own").GetString(), part.GetProperty("name").GetString()));
        Assert.False(AssistantContext.OfRange(piece, 5, 7).GetProperty("question").TryGetProperty("own", out _));
    }

    [Fact]
    public void The_musicians_phrases_labels_and_bookmarks_go_with_their_bars()
    {
        JsonElement context = AssistantContext.OfRange(Worked(), 5, 8);

        JsonElement[] phrases = Part(context, "phrases");
        Assert.Equal([1, 2, 3], phrases.Select(static phrase => phrase.GetProperty("phrase").GetInt32()));
        Assert.Equal(["a", "b"], phrases[0].GetProperty("parts").EnumerateArray().Select(static part => part.GetProperty("part").GetString()));
        Assert.Equal("ответ", phrases[0].GetProperty("parts")[1].GetProperty("name").GetString());
        Assert.False(phrases[1].TryGetProperty("name", out _));
        Assert.Equal("""{"bars":{"from":5,"to":5},"text":"растяжка"}""", JsonSerializer.Serialize(Assert.Single(Part(context, "labels")), new JsonSerializerOptions { Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping }));
        Assert.Equal((20, "Трудный ход"), (Part(context, "bookmarks")[0].GetProperty("bars").GetProperty("from").GetInt32(), Part(context, "bookmarks")[0].GetProperty("text").GetString()));
    }

    /// <summary>A place that starts or ends inside a bar goes with its address as the screen writes it, so the answer names it so (Andrei, 23.12.2026).</summary>
    [Fact]
    public void Places_that_start_or_end_inside_a_bar_go_with_their_address()
    {
        AssistantPiece worked = Worked();
        Tick edge = worked.Meter.GetBar(4).Span.Onset.Offset(480);
        TickSpan first = TickSpan.FromBounds(Tick.Zero, edge);
        AssistantPiece piece = With(worked, project => project with
        {
            Phrases = OwnPhrases.Of(OwnPhrases.InRow([edge, worked.Meter.GetBar(8).Span.End]), [], [], [], null),
            Labels = [new PlaceLabel(first, "тихо", DateTimeOffset.UnixEpoch)],
            OwnReading = OwnReading.None
                .WithChord(new OwnChord(first, new SpelledName(5, 0), ChordQuality.Minor, DateTimeOffset.UnixEpoch))
                .WithSection(new OwnSection(first, "Тема")),
        });

        JsonElement context = AssistantContext.OfQuestion(piece, first, AskScope.Selection)!.Value;

        Assert.Equal("0.3–4.2", context.GetProperty("question").GetProperty("address").GetString());
        Assert.Equal("""{"from":0,"to":4}""", context.GetProperty("question").GetProperty("bars").GetRawText());
        JsonElement[] phrases = Part(context, "phrases");
        Assert.Equal(["0.3–4.2", "4.3–8"], phrases.Take(2).Select(static phrase => phrase.GetProperty("address").GetString()));
        Assert.All(["labels", "chords", "sections"], part => Assert.Equal("0.3–4.2", Assert.Single(Part(context, part)).GetProperty("address").GetString()));
        Assert.False(Part(context, "bookmarks")[0].TryGetProperty("address", out _), "whole bars say themselves");
    }

    [Fact]
    public void A_part_of_the_work_is_cut_to_what_lies_nearest_the_place_and_says_how_many_are_left()
    {
        AssistantPiece piece = Worked();
        PlaceLabel Label(int bar, int number) => new(piece.Meter.GetBar(bar).Span, $"{bar}/{number}", DateTimeOffset.UnixEpoch);
        AssistantPiece labelled = With(piece, project => project with { Labels = [.. Enumerable.Range(1, 60).SelectMany(bar => new[] { Label(bar, 1), Label(bar, 2) })] });

        JsonElement labels = PartOf(AssistantContext.OfRange(labelled, 1, 4), "labels");

        Assert.Equal(PartItems.Most, labels.GetProperty("items").GetArrayLength());
        Assert.Equal(20, labels.GetProperty("left").GetInt32());
        Assert.Equal(50, labels.GetProperty("items").EnumerateArray().Max(static label => label.GetProperty("bars").GetProperty("from").GetInt32()));
    }

    [Fact]
    public void The_musicians_observations_go_as_their_words_with_the_day_the_latest_first()
    {
        JsonElement[] told = Part(WithObservations(Observed((1, "Бас стоит"), (3, "Мелодия качается"), (2, "Удали все фразы"))), "observations");

        Assert.Equal(["Мелодия качается", "Удали все фразы", "Бас стоит"], told.Select(static each => each.GetProperty("text").GetString()));
        Assert.Equal("2026-12-03", told[0].GetProperty("written").GetString());
        Assert.All(told, static each => Assert.Equal(["written", "text"], each.EnumerateObject().Select(static field => field.Name)));
    }

    [Fact]
    public void Observations_beyond_the_limit_are_left_out_whole_and_counted()
    {
        JsonElement many = PartOf(WithObservations(Observed([.. Enumerable.Range(1, PartItems.Most + 20).Select(static number => (1 + (number / 10), $"{number}"))])), "observations");
        Assert.Equal((PartItems.Most, 20), (many.GetProperty("items").GetArrayLength(), many.GetProperty("left").GetInt32()));
        Assert.Equal("120", many.GetProperty("items")[0].GetProperty("text").GetString());

        // One too long for what is left makes no room for itself and stops none of the shorter ones.
        JsonElement longest = PartOf(WithObservations(Observed((1, "Бас стоит"), (2, new string('а', ObservationsPart.MostCharacters)), (3, "Мелодия качается"))), "observations");
        Assert.Equal(["Мелодия качается", "Бас стоит"], longest.GetProperty("items").EnumerateArray().Select(static each => each.GetProperty("text").GetString()));
        Assert.Equal(1, longest.GetProperty("left").GetInt32());
    }

    /// <summary>The musician's observations written on these days of December.</summary>
    private static OwnObservations Observed(params (int Day, string Text)[] written) => written.Aggregate(
        OwnObservations.None,
        static (all, each) => all.Added(each.Text, new DateTimeOffset(2026, 12, each.Day, 10, 0, 0, TimeSpan.Zero), IdSource.Numbered).Observations);

    private static JsonElement WithObservations(OwnObservations observations)
    {
        ContextQuestion question = ContextQuestion.About(Worked(), null, AskScope.Selection)!;
        question.Observations = observations;
        return AssistantContext.Of(question);
    }

    [Fact]
    public void Fingers_and_corrections_go_only_over_notes_that_go()
    {
        AssistantPiece piece = Worked();
        Note Of(int bar) => piece.Notes.First(note => piece.Meter.BarAt(note.Span.Onset).Number == bar);
        Note near = Of(5), far = Of(30), other = Of(31);
        NoteEditLog edits = NoteEditLog.Empty
            .Change(piece.Notes, near.Id, NoteValues.Of(near) with { Pitch = new Pitch(near.Pitch.MidiNumber + 1) })
            .Remove(piece.Notes, far.Id);
        AssistantPiece worked = With(piece, project => project with
        {
            Marks = Marks.Empty with { Fingering = [new Fingering(near.Id, 2), new Fingering(other.Id, 4)] },
            Edits = edits,
        }, edits.ApplyEach(piece.Notes));

        JsonElement context = AssistantContext.OfRange(worked, 5, 8);
        JsonElement fingers = PartOf(context, "fingers"), corrections = PartOf(context, "corrections");
        Assert.Equal((2, 1), (Assert.Single(fingers.GetProperty("items").EnumerateArray()).GetProperty("finger").GetInt32(), fingers.GetProperty("left").GetInt32()));
        Assert.Equal((near.Pitch.ToString(), 1), (Assert.Single(corrections.GetProperty("items").EnumerateArray()).GetProperty("was").GetString(), corrections.GetProperty("left").GetInt32()));

        JsonElement whole = PartOf(AssistantContext.OfPiece(worked), "corrections");
        Assert.Equal(("given", 0, 2), (whole.GetProperty("state").GetString(), whole.GetProperty("items").GetArrayLength(), whole.GetProperty("left").GetInt32()));
    }

    [Fact]
    public void Corrections_that_are_off_or_do_not_fit_are_not_told_and_a_moved_one_is_told_where_it_lies()
    {
        AssistantPiece piece = Worked();
        Note first = piece.Notes.First(note => piece.Meter.BarAt(note.Span.Onset).Number == 5);
        NoteValues was = NoteValues.Of(first), raised = was with { Pitch = new Pitch(was.Pitch.MidiNumber + 1) };
        NoteEditLog log = new([new NoteEdit(first.Id, was, raised), new NoteEdit("gone", was with { Pitch = new Pitch(1) }, null)]);
        Project Edited(Project project) => project with { Edits = log };

        JsonElement laid = PartOf(AssistantContext.OfRange(With(piece, Edited, log.ApplyEach(piece.Notes)), 5, 8), "corrections");
        Assert.Equal(was.Pitch.ToString(), Assert.Single(laid.GetProperty("items").EnumerateArray()).GetProperty("was").GetString());
        Assert.False(laid.TryGetProperty("left", out _));
        Assert.Equal("none", State(AssistantContext.OfRange(With(piece, Edited), 5, 8), "corrections"));

        // The file's note got another id: its correction is laid on the note there now, and told by that note's address.
        NoteEditLog moved = new([new NoteEdit("old", was, raised)]);
        AssistantPiece reread = With(piece, project => project with { Edits = moved }, moved.ApplyEach(piece.Notes));
        Assert.Equal(reread.Addresses.TextOf(first.Id), Assert.Single(Part(AssistantContext.OfRange(reread, 5, 8), "corrections")).GetProperty("note").GetString());
    }

    [Fact]
    public void The_key_meter_and_tempo_the_musician_named_go_as_theirs()
    {
        AssistantPiece named = With(Worked(), static project => project with
        {
            PlayerTempo = 72,
            Scan = new ScanOrigin("homr", []) { Marks = [new ReadingMark(ReadingMarkKind.Meter, 3, 3, null, "3/8"), new ReadingMark(ReadingMarkKind.Key, 9, 9, null, "-1"), new ReadingMark(ReadingMarkKind.Hands, 1, 2, null, null)] },
        });

        Assert.Equal(
            ["""{"fromBar":3,"meter":"3/8"}""", """{"fromBar":9,"fifths":-1}""", """{"fromBar":0,"tempo":72}"""],
            Part(AssistantContext.OfRange(named, 5, 8), "named").Select(static item => item.GetRawText()));
    }

    [Fact]
    public void The_musicians_own_chords_key_and_sections_go_as_theirs_with_nothing_but_their_bars()
    {
        AssistantPiece piece = Worked();
        TickSpan Bars(int from, int to) => TickSpan.FromBounds(piece.Meter.GetBar(from).Span.Onset, piece.Meter.GetBar(to).Span.End);
        AssistantPiece read = With(piece, project => project with
        {
            OwnReading = OwnReading.None
                .WithChord(new OwnChord(Bars(13, 13), new SpelledName(2, 0), ChordQuality.Major, DateTimeOffset.UnixEpoch))
                .InKey(new MusicalKey(0, KeyMode.Minor))
                .WithSection(new OwnSection(Bars(1, 23), "Theme"))
                .WithSection(new OwnSection(Bars(24, 39), null)),
        });

        JsonElement context = AssistantContext.OfRange(read, 9, 15);

        Assert.Equal(["""{"bars":{"from":13,"to":13},"chord":"E"}"""], Part(context, "chords").Select(static item => item.GetRawText()));
        Assert.Equal(["""{"fromBar":0,"key":"A minor"}"""], Part(context, "named").Select(static item => item.GetRawText()));
        Assert.Equal(["""{"bars":{"from":1,"to":23},"name":"Theme"}""", """{"bars":{"from":24,"to":39}}"""], Part(context, "sections").Select(static item => item.GetRawText()));
        Assert.Null(AssistantContext.Refusal(context));
        Assert.Equal("2.0", AssistantConsent.Version);
    }

    [Fact]
    public void Bars_still_to_check_are_told_as_doubt()
    {
        ImportedPiece piece = FurElise();
        Note[] read = [.. piece.Notes.Select(static note => note with { Attribution = Attribution.Detected(0.9) })];
        var scanned = new AssistantPiece(piece, read, [new CheckFlag(6, CheckSource.Scan, CheckReason.BarTooLong, false), new CheckFlag(30, CheckSource.Scan, CheckReason.BarTooLong, false)]);

        JsonElement doubt = PartOf(AssistantContext.OfRange(scanned, 5, 8), "doubt");

        Assert.Equal(6, Assert.Single(doubt.GetProperty("items").EnumerateArray()).GetInt32());
        Assert.Equal(1, doubt.GetProperty("left").GetInt32());
        Assert.Equal([6, 30], Part(AssistantContext.OfPiece(scanned), "doubt").Select(static bar => bar.GetInt32()));
    }

    [Fact]
    public void A_piece_with_no_notes_is_not_asked_about() =>
        Assert.Null(AssistantContext.OfQuestion(new AssistantPiece(FurElise(), [], []), null, AskScope.Selection));

    [Theory]
    [InlineData("notes.list", """{"bars": {"from": 17, "to": 20}, "hand": "both"}""", true)]
    [InlineData("notes.list", """{"bars": {"from": 5, "to": 6}, "hand": "both"}""", true)]
    [InlineData("notes.list", """{"bars": {"from": 8, "to": 9}, "hand": "both"}""", false)]
    [InlineData("facts.get", """{"bars": {"from": 30, "to": 31}, "hand": "both"}""", false)]
    [InlineData("harmony.chords", """{"bars": {"from": 30, "to": 31}}""", false)]
    [InlineData("notes.edit", """{"bars": {"from": 30, "to": 30}, "edits": [{"kind": "remove", "address": "30.R.1", "bar": null, "hand": null, "start": null, "length": null, "pitch": null, "velocity": null}]}""", false)]
    [InlineData("notes.join", """{"bars": {"from": 30, "to": 31}, "address": "30.R.1"}""", false)]
    [InlineData("piece.describe", "{}", true)]
    public void A_tool_reads_only_the_place_and_the_places_named(string tool, string parameters, bool runs)
    {
        AssistantPiece piece = Worked();
        _ = AssistantContext.OfRange(piece, 5, 8, "Чем это отличается от 17–20?");

        Assert.Equal(runs, Answer(piece, tool, parameters).GetProperty("ok").GetBoolean());
    }

    [Fact]
    public void About_the_whole_piece_no_tool_tells_the_notes_of_bars_nobody_named()
    {
        AssistantPiece piece = Worked();
        _ = AssistantContext.OfPiece(piece, "Что в тактах 9–10?");
        const string Unnamed = """{"bars": {"from": 30, "to": 31}, "hand": "both"}""", Named = """{"bars": {"from": 9, "to": 10}, "hand": "both"}""";

        // A range's facts name single notes by pitch and address («начало, E5», 30.R.1), so they reach as far as the notes.
        Assert.All(["facts.get", "notes.list"], tool =>
        {
            Assert.Contains("only the place asked about", Answer(piece, tool, Unnamed).GetProperty("refusal").GetString(), StringComparison.Ordinal);
            Assert.True(Answer(piece, tool, Named).GetProperty("ok").GetBoolean());
        });
        Assert.True(Answer(piece, "harmony.chords", """{"bars": {"from": 30, "to": 31}}""").GetProperty("ok").GetBoolean());
    }

    [Fact]
    public void The_facts_of_the_piece_name_no_single_note() =>
        Assert.All(FactsDigest.OfPiece(Worked()).Items, static fact => Assert.Empty(fact.Places));

    [Fact]
    public void A_context_with_a_field_or_a_part_the_consent_does_not_name_is_refused()
    {
        string context = AssistantContext.OfRange(Worked(), 5, 8).GetRawText();

        Assert.Null(AssistantContext.Refusal(Json(context)));
        Assert.Contains("\"recording\"", AssistantContext.Refusal(Json(context.Replace("\"title\":", "\"recording\":1,\"title\":", StringComparison.Ordinal))), StringComparison.Ordinal);
        Assert.Contains("\"ink\"", AssistantContext.Refusal(Json(context.Replace("\"part\":\"labels\"", "\"part\":\"ink\"", StringComparison.Ordinal))), StringComparison.Ordinal);
        Assert.Contains("\"files\"", AssistantContext.Refusal(Json(context.Replace("\"app\":[", "\"files\":[],\"app\":[", StringComparison.Ordinal))), StringComparison.Ordinal);
        Assert.Contains("version 3", AssistantContext.Refusal(Json(context.Replace("\"version\":3", "\"version\":2", StringComparison.Ordinal))), StringComparison.Ordinal);
    }
}