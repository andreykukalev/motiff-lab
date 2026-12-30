using System.Text.Json;

using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Tests.Analysis;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// The musician's own phrases through the facade (decision record 0043; contract 18): a piece opens with none, each edit
/// (a boundary set, a phrase divided, a boundary moved or taken away, a name, the place stopped at) is one step that
/// answers the state before it for Undo, an edit never changes the selection, a correction of the notes leaves the
/// phrases where they are, and the shelf's arrows ask where to go.
/// </summary>
public class OwnPhrasesFacadeTests
{
    private const long End = 75600;

    private static readonly byte[] s_file = File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"));

    private readonly MusicCoreFacade _facade = new();

    /// <summary>The example the app carries, opened in Russian as piece 1 for each test.</summary>
    public OwnPhrasesFacadeTests() =>
        Assert.Equal(1, Json(_facade.Open("FurElise.musicxml", s_file, """{"id": "p_marks", "language": "ru"}""")).GetProperty("piece").GetInt32());

    private JsonElement Edit(string request) => Call(_facade, "phrases.edit", request);

    /// <summary>Where the phrases of a state end.</summary>
    private static long[] Ends(JsonElement answer, string state = "state") =>
        [.. answer.GetProperty(state).GetProperty("spans").EnumerateArray().Select(static span => span.GetProperty("end").GetInt64())];

    private static long[] Ticks(JsonElement answer, string list, string state = "state") =>
        [.. answer.GetProperty(state).GetProperty(list).EnumerateArray().Select(static tick => tick.GetInt64())];

    private static (int Number, long Onset, long End)[] Phrases(JsonElement answer) =>
        [.. answer.GetProperty("phrases").EnumerateArray().Select(static phrase => (phrase.GetProperty("number").GetInt32(), phrase.GetProperty("onset").GetInt64(), phrase.GetProperty("end").GetInt64()))];

    [Fact]
    public void A_piece_opens_with_no_phrases_and_a_boundary_set_makes_the_phrase_that_ends_there()
    {
        JsonElement none = Call(_facade, "phrases");
        Assert.Empty(none.GetProperty("phrases").EnumerateArray());
        Assert.Empty(none.GetProperty("sections").EnumerateArray());

        JsonElement first = Edit("""{"start": 2880}""");
        Assert.Equal([(1, 0L, 2880L)], Phrases(first));
        Assert.Empty(Ends(first, state: "previous"));

        // A second boundary ends the next phrase, which starts where the first ended; one inside a phrase divides it in two.
        JsonElement second = Edit("""{"start": 5760}""");
        Assert.Equal([(1, 0L, 2880L), (2, 2880L, 5760L)], Phrases(second));
        Assert.Equal([2880L], Ends(second, state: "previous"));
        Assert.Equal([(1, 0L, 1440L), (2, 1440L, 2880L), (3, 2880L, 5760L)], Phrases(Edit("""{"start": 1440}""")));

        // The last phrase may end with the piece; nothing is marked past it, at its start or before it.
        Assert.Equal(End, Phrases(Edit($$"""{"start": {{End}}}"""))[^1].End);
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", $$"""{"start": {{End + 1}}}"""));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"start": 0}"""));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"start": -480}"""));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"reset": true}"""));
    }

    [Fact]
    public void A_boundary_is_set_at_the_first_note_from_the_tick_asked_and_moved_to_the_note_nearest()
    {
        long[] onsets = [.. PieceImporter.Import("FurElise.musicxml", s_file).Piece!.Notes.Select(static note => note.Span.Onset.Value).Distinct().Order()];
        long between = onsets.First(onset => onset > 2880) - 1;

        long set = Assert.Single(Ends(Edit($$"""{"start": {{between}}}""")));
        Assert.Equal(onsets.First(onset => onset >= between), set);

        JsonElement moved = Edit($$$"""{"move": {"from": {{{set}}}, "to": {{{onsets.First(onset => onset > set) + 1}}}}}""");
        Assert.Equal([onsets.First(onset => onset > set)], Ends(moved));
        Assert.Equal([set], Ends(moved, state: "previous"));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"move": {"from": 11, "to": 480}}"""));
    }

    [Fact]
    public void A_phrase_is_divided_into_lettered_parts_and_a_boundary_taken_away_joins_what_it_divided()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760));

        JsonElement divided = Edit("""{"split": 1440}""");

        JsonElement[] parts = [.. divided.GetProperty("phrases")[0].GetProperty("parts").EnumerateArray()];
        Assert.Equal([(0, "а", 0L, 1440L), (1, "б", 1440L, 2880L)], parts.Select(static part => (part.GetProperty("index").GetInt32(), part.GetProperty("letter").GetString()!, part.GetProperty("onset").GetInt64(), part.GetProperty("end").GetInt64())));
        Assert.Empty(divided.GetProperty("phrases")[1].GetProperty("parts").EnumerateArray());
        Assert.Equal([1440L], Ticks(divided, "cuts"));
        // A part's boundary stands inside a phrase: none where nothing is marked.
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"split": 9600}"""));

        Assert.Empty(Edit("""{"remove": 1440}""").GetProperty("phrases")[0].GetProperty("parts").EnumerateArray());
        Assert.Equal([(1, 0L, 5760L)], Phrases(Edit("""{"remove": 2880}""")));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"remove": 2880}"""));
    }

    [Fact]
    public void A_phrase_and_a_part_are_named_and_a_blank_name_takes_the_name_away()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760));
        Edit("""{"split": 4320}""");

        Edit("""{"name": {"at": 2880, "name": " Ответ "}}""");
        JsonElement named = Edit("""{"name": {"at": 4320, "part": true, "name": "повтор"}}""");

        JsonElement answer = named.GetProperty("phrases")[1];
        Assert.Equal("Ответ", answer.GetProperty("name").GetString());
        Assert.Equal([null, "повтор"], answer.GetProperty("parts").EnumerateArray().Select(static part => part.GetProperty("name").GetString()));
        Assert.Equal(JsonValueKind.Null, named.GetProperty("phrases")[0].GetProperty("name").ValueKind);
        Assert.Equal(JsonValueKind.Null, Edit("""{"name": {"at": 2880, "name": " "}}""").GetProperty("phrases")[1].GetProperty("name").ValueKind);
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"name": {"at": 1440, "name": "x"}}"""));
    }

    [Fact]
    public void Undo_puts_the_state_before_a_step_back_and_is_refused_once_the_phrases_changed_since()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760));
        JsonElement step = Edit("""{"remove": 2880}""");
        string undo = $$"""{"restore": {{step.GetProperty("previous").GetRawText()}}, "expected": {{step.GetProperty("state").GetRawText()}}}""";

        JsonElement undone = Edit(undo);

        Assert.Equal([2880L, 5760L], Ends(undone));
        Assert.Equal(step.GetProperty("state").GetRawText(), undone.GetProperty("previous").GetRawText());
        // The same Undo again: the phrases are no longer the ones the step left.
        Assert.Equal("unavailable", Error(_facade, "phrases.edit", undo));
        Assert.Equal([2880L, 5760L], Ends(Call(_facade, "phrases")));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", $$"""{"restore": {{step.GetProperty("previous").GetRawText()}}}"""));
    }

    /// <summary>«Сделать фразой» and «Убрать фразу» (#1430, #1431): the place as it is, its bookmark's name, and «Вернуть» with the name.</summary>
    [Fact]
    public void A_place_is_made_a_phrase_under_its_name_and_taken_away_and_brought_back()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880));
        Call(_facade, "bookmark.add", """{"bars": {"first": 9, "last": 12}, "title": "Побочная", "now": "2026-12-30T10:00:00Z"}""");
        JsonElement place = Call(_facade, "bookmarks").GetProperty("bookmarks").EnumerateArray().Single(static each => each.GetProperty("title").GetString() == "Побочная");
        (long onset, long end) = (place.GetProperty("span").GetProperty("onset").GetInt64(), place.GetProperty("span").GetProperty("end").GetInt64());

        JsonElement made = Edit($$"""{"make": {"onset": {{onset}}, "end": {{end}} } }""");

        Assert.Equal([(1, 0L, 2880L), (2, onset, end)], Phrases(made));
        Assert.Equal("Побочная", made.GetProperty("phrases")[1].GetProperty("name").GetString());
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", $$"""{"make": {"onset": {{onset - 1440}}, "end": {{onset + 1440}} } }"""));

        JsonElement gone = Edit($$"""{"unmake": {{onset}}}""");
        Assert.Equal([(1, 0L, 2880L)], Phrases(gone));
        Assert.Contains(Call(_facade, "bookmarks").GetProperty("bookmarks").EnumerateArray(), static each => each.GetProperty("title").GetString() == "Побочная");
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", $$"""{"unmake": {{onset}}}"""));

        JsonElement back = Edit($$"""{"restore": {{gone.GetProperty("previous").GetRawText()}}, "expected": {{gone.GetProperty("state").GetRawText()}}}""");
        Assert.Equal(made.GetProperty("phrases").GetRawText(), back.GetProperty("phrases").GetRawText());
    }

    /// <summary>Andrei's answer 6 of 22.12 (kit, «Граница фразы без ×»): Undo of a boundary taken away brings it back with the phrases' and the parts' names.</summary>
    [Fact]
    public void Undo_of_a_boundary_taken_away_brings_it_back_with_the_names_of_both_phrases_and_their_parts()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760));
        Edit("""{"split": 4320}""");
        Edit("""{"name": {"at": 0, "name": "Вопрос"}}""");
        Edit("""{"name": {"at": 2880, "name": "Ответ"}}""");
        JsonElement named = Edit("""{"name": {"at": 4320, "part": true, "name": "повтор"}}""");

        static IEnumerable<string?> Names(JsonElement answer) => answer.GetProperty("phrases").EnumerateArray().Select(static phrase => phrase.GetProperty("name").GetString());
        static IEnumerable<string?> PartNames(JsonElement phrase) => phrase.GetProperty("parts").EnumerateArray().Select(static part => part.GetProperty("name").GetString());

        // The boundary between them taken away: one phrase, which keeps the first one's name; the second's is gone with its start.
        JsonElement removed = Edit("""{"remove": 2880}""");
        Assert.Equal(["Вопрос"], Names(removed));

        JsonElement undone = Edit($$"""{"restore": {{removed.GetProperty("previous").GetRawText()}}, "expected": {{removed.GetProperty("state").GetRawText()}}}""");

        Assert.Equal([(1, 0L, 2880L), (2, 2880L, 5760L)], Phrases(undone));
        Assert.Equal(["Вопрос", "Ответ"], Names(undone));
        Assert.Equal([null, "повтор"], PartNames(undone.GetProperty("phrases")[1]));
        Assert.Equal(named.GetProperty("state").GetRawText(), undone.GetProperty("state").GetRawText());
    }

    [Fact]
    public void The_place_stopped_at_is_remembered_and_the_arrows_go_by_phrases_or_while_in_a_part_by_parts()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760, 10560));
        Edit("""{"split": 4320}""");

        JsonElement remembered = Edit("""{"remember": 4800}""").GetProperty("remembered");
        Assert.Equal((4320L, 5760L, 2, 1), (remembered.GetProperty("onset").GetInt64(), remembered.GetProperty("end").GetInt64(), remembered.GetProperty("phrase").GetInt32(), remembered.GetProperty("part").GetInt32()));

        static (long, long)? Place(JsonElement answer) => answer.GetProperty("place") is { ValueKind: JsonValueKind.Object } place
            ? (place.GetProperty("onset").GetInt64(), place.GetProperty("end").GetInt64())
            : null;
        // From a phrase to the phrase beside it; from a part to the part beside it, then to the next phrase.
        Assert.Equal((2880L, 5760L), Place(Call(_facade, "phrases.neighbour", """{"place": {"onset": 0, "end": 2880}, "cursor": 0, "after": true}""")));
        Assert.Equal((4320L, 5760L), Place(Call(_facade, "phrases.neighbour", """{"place": {"onset": 2880, "end": 4320}, "cursor": 0, "after": true}""")));
        Assert.Equal((5760L, 10560L), Place(Call(_facade, "phrases.neighbour", """{"place": {"onset": 4320, "end": 5760}, "cursor": 0, "after": true}""")));
        Assert.Null(Place(Call(_facade, "phrases.neighbour", """{"place": {"onset": 0, "end": 2880}, "cursor": 0, "after": false}""")));
        // With no place chosen, from the cursor: back to the last phrase that starts before it, on to the first after it.
        Assert.Equal((2880L, 5760L), Place(Call(_facade, "phrases.neighbour", """{"cursor": 3000, "after": false}""")));
        Assert.Equal((0L, 2880L), Place(Call(_facade, "phrases.neighbour", """{"cursor": 2880, "after": false}""")));
        Assert.Equal((5760L, 10560L), Place(Call(_facade, "phrases.neighbour", """{"cursor": 3000, "after": true}""")));
        Assert.Equal("badRequest", Error(_facade, "phrases.neighbour", """{"cursor": 0}"""));
    }

    [Fact]
    public void The_sections_of_the_form_are_read_over_the_phrases_each_starting_at_one()
    {
        JsonElement marked = FacadePhrases.Mark(_facade, 1, Phrased.FurElise);

        Assert.Equal(21, marked.GetProperty("phrases").GetArrayLength());
        JsonElement[] sections = [.. marked.GetProperty("sections").EnumerateArray()];
        Assert.Equal("A", sections[0].GetProperty("label").GetString());
        Assert.True(sections.Length > 1);
        (int, long, long)[] phrases = Phrases(marked);
        Assert.All(sections, section => Assert.Contains(phrases, phrase => phrase.Item1 == section.GetProperty("phrase").GetInt32() && phrase.Item2 == section.GetProperty("passage").GetProperty("onset").GetInt64()));
        Assert.Equal(sections.Length, Call(_facade, "dna").GetProperty("form").GetProperty("sections").GetArrayLength());
    }

    [Fact]
    public void An_edit_never_changes_the_selection_even_one_that_was_the_phrase()
    {
        JsonElement selectable = FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760)).GetProperty("phrases")[1].GetProperty("selectable");
        Call(_facade, "select", $$"""{"span": {{selectable.GetRawText()}}}""");

        Edit("""{"remove": 2880}""");

        JsonElement motif = Json(_facade.Call(1, "project.save")).GetProperty("workspace").GetProperty("motifs")[0];
        Assert.Equal(selectable.GetProperty("onset").GetInt64(), motif.GetProperty("onset").GetInt64());
        Assert.Equal(selectable.GetProperty("end").GetInt64() - selectable.GetProperty("onset").GetInt64(), motif.GetProperty("duration").GetInt64());
    }

    [Fact]
    public void A_correction_of_the_notes_leaves_the_musician_s_phrases_where_they_are()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760));
        string state = Edit("""{"split": 1440}""").GetProperty("state").GetRawText();
        string note = Call(_facade, "corrections", """{"bar": 4}""").GetProperty("notes")[0].GetProperty("id").GetString()!;

        Call(_facade, "corrections.remove", $$"""{"bar": 4, "id": "{{note}}"}""");

        JsonElement again = Call(_facade, "phrases");
        Assert.Equal(state, again.GetProperty("state").GetRawText());
        Assert.Equal(2, again.GetProperty("phrases").GetArrayLength());
    }

    private static (long Onset, long End, int FirstBar, int LastBar)? Unmarked(JsonElement answer) =>
        answer.GetProperty("unmarked") is { ValueKind: JsonValueKind.Object } rest
            ? (rest.GetProperty("onset").GetInt64(), rest.GetProperty("end").GetInt64(), rest.GetProperty("firstBar").GetInt32(), rest.GetProperty("lastBar").GetInt32())
            : null;

    /// <summary>
    /// Andrei's answer 2 of 22.12 (brief 4.3.11, 4.3.18): what lies after the last boundary is the unmarked rest, no phrase:
    /// it has no number, is not among "phrases" and no arrow goes into it, until a boundary at the piece's end closes the
    /// last phrase.
    /// </summary>
    [Fact]
    public void After_the_last_boundary_the_piece_is_unmarked_until_a_boundary_at_its_end_closes_the_last_phrase()
    {
        Assert.Equal((0L, End, 0, 105), Unmarked(Call(_facade, "phrases")));

        JsonElement marked = Edit("""{"start": 2880}""");
        Assert.Equal([(1, 0L, 2880L)], Phrases(marked));
        Assert.Equal((2880L, End, 4, 105), Unmarked(marked));
        // From the last phrase, and from the rest itself, no arrow goes forwards; back from the rest goes to the last phrase.
        Assert.Equal(JsonValueKind.Null, Call(_facade, "phrases.neighbour", """{"place": {"onset": 0, "end": 2880}, "cursor": 0, "after": true}""").GetProperty("place").ValueKind);
        Assert.Equal(JsonValueKind.Null, Call(_facade, "phrases.neighbour", """{"cursor": 40000, "after": true}""").GetProperty("place").ValueKind);
        Assert.Equal(0, Call(_facade, "phrases.neighbour", """{"cursor": 40000, "after": false}""").GetProperty("place").GetProperty("onset").GetInt64());
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"split": 40000}"""));
        Assert.Equal("badRequest", Error(_facade, "phrases.edit", """{"name": {"at": 2880, "name": "кода"}}"""));

        // A boundary asked past the last note lands at the piece's end and closes the last phrase: nothing is unmarked.
        JsonElement closed = Edit($$"""{"start": {{End - 1}}}""");
        Assert.Equal([(1, 0L, 2880L), (2, 2880L, End)], Phrases(closed));
        Assert.Null(Unmarked(closed));
        Assert.Equal(2880, Call(_facade, "phrases.neighbour", """{"place": {"onset": 0, "end": 2880}, "cursor": 0, "after": true}""").GetProperty("place").GetProperty("onset").GetInt64());

        // The closing boundary taken away, or moved off the end, leaves the rest unmarked again; Undo closes it again.
        JsonElement removed = Edit($$"""{"remove": {{End}}}""");
        Assert.Equal((2880L, End, 4, 105), Unmarked(removed));
        JsonElement undone = Edit($$"""{"restore": {{removed.GetProperty("previous").GetRawText()}}, "expected": {{removed.GetProperty("state").GetRawText()}} }""");
        Assert.Null(Unmarked(undone));
        JsonElement moved = Edit($$"""{"move": {"to": 5760, "from": {{End}} } }""");
        Assert.Equal([(1, 0L, 2880L), (2, 2880L, 5760L)], Phrases(moved));
        Assert.Equal(5760, Unmarked(moved)!.Value.Onset);
    }

    /// <summary>The file keeps whether the last phrase is closed at the piece's end ("toEnd"), and a piece opened again has it so.</summary>
    [Fact]
    public void A_last_phrase_closed_at_the_pieces_end_is_saved_so_and_an_unmarked_rest_stays_unmarked()
    {
        Edit("""{"start": 2880}""");
        byte[] unmarked = SavedFile(_facade);
        Edit($$"""{"start": {{End}}}""");
        byte[] closed = SavedFile(_facade);

        JsonElement Kept(byte[] file) => JsonDocument.Parse(file).RootElement.GetProperty("workspace").GetProperty("phrases");
        Assert.False(Kept(unmarked).TryGetProperty("toEnd", out _));
        Assert.True(Kept(closed).GetProperty("toEnd").GetBoolean());

        JsonElement Opened(byte[] file)
        {
            var again = new MusicCoreFacade();
            again.Open("FurElise.motiff.json", file, """{"language": "ru"}""");
            return Call(again, "phrases");
        }

        Assert.Null(Unmarked(Opened(closed)));
        Assert.Equal((2880L, End, 4, 105), Unmarked(Opened(unmarked)));
        // Closed when the piece ended elsewhere (its notes read again since): the last phrase runs to the end it has now.
        JsonElement elsewhere = Opened(System.Text.Encoding.UTF8.GetBytes(System.Text.Encoding.UTF8.GetString(closed).Replace($"{End}", $"{End - 960}", StringComparison.Ordinal)));
        Assert.Equal([(1, 0L, 2880L), (2, 2880L, End)], Phrases(elsewhere));
        Assert.Null(Unmarked(elsewhere));
    }

    /// <summary>
    /// The migration's rule for the end (Andrei's answer 2 of 22.12): an earlier version's found phrases ran to the piece's
    /// end by themselves, so after the last boundary the musician set there the piece is unmarked; only a boundary they
    /// had set at the piece's end itself keeps the last phrase closed.
    /// </summary>
    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void An_earlier_files_last_boundary_leaves_the_rest_unmarked_unless_it_was_the_pieces_end(bool atEnd)
    {
        static JsonElement Opened(string added)
        {
            var file = System.Text.Json.Nodes.JsonNode.Parse(Tests.Projects.GoldenFiles.Kept("v24-worked.motiff.json"))!.AsObject();
            file["workspace"]!["phrases"] = System.Text.Json.Nodes.JsonNode.Parse($$"""{"short":{"added":[],"removed":[]},"sentences":{"added":[],"removed":[]},"removed":[],"added":{{added}} }""");
            var earlier = new MusicCoreFacade();
            earlier.Open("worked.motiff.json", System.Text.Encoding.UTF8.GetBytes(file.ToJsonString()), """{"language": "ru"}""");
            return Call(earlier, "phrases");
        }

        long end = Unmarked(Opened("[]"))!.Value.End;

        JsonElement migrated = Opened(atEnd ? $"[1920,{end}]" : "[1920]");

        Assert.Equal(atEnd ? [(1, 0L, 1920L), (2, 1920L, end)] : [(1, 0L, 1920L)], Phrases(migrated));
        Assert.Equal(atEnd ? null : 1920L, Unmarked(migrated)?.Onset);
    }

    [Fact]
    public void The_phrases_are_saved_with_the_piece_and_come_back_when_it_is_opened_again()
    {
        FacadePhrases.Mark(_facade, 1, Phrased.Own(2880, 5760));
        Edit("""{"split": 1440}""");
        Edit("""{"name": {"at": 0, "name": "Вопрос"}}""");
        string state = Edit("""{"remember": 3000}""").GetProperty("state").GetRawText();

        var again = new MusicCoreFacade();
        again.Open("FurElise.motiff.json", SavedFile(_facade), """{"language": "ru"}""");

        Assert.Equal(state, Call(again, "phrases").GetProperty("state").GetRawText());
    }

    /// <summary>«Разделить здесь» says the letters its two parts get, and they come with the phrase: one more than it has parts, two for a phrase whole.</summary>
    [Fact]
    public void Each_phrase_answers_the_letters_its_parts_would_have_with_one_more()
    {
        static string[] Letters(JsonElement answer, int phrase) =>
            [.. answer.GetProperty("phrases")[phrase].GetProperty("splitLetters").EnumerateArray().Select(static letter => letter.GetString()!)];

        JsonElement whole = Edit("""{"start": 2880}""");
        Assert.Equal(["а", "б"], Letters(whole, 0));

        JsonElement divided = Edit("""{"split": 1440}""");
        Assert.Equal(["а", "б", "в"], Letters(divided, 0));
        Assert.Equal([.. divided.GetProperty("phrases")[0].GetProperty("parts").EnumerateArray().Select(static part => part.GetProperty("letter").GetString()!)], Letters(divided, 0)[..2]);
    }

    /// <summary>
    /// «Две фразы рядом» (brief 4.3.18): the example's theme and its return, each from its upbeat, bar by bar. The pickup
    /// stands beside the upbeat that ends bar 4, and only the two bars the phrases end with hold other notes.
    /// </summary>
    [Fact]
    public void Two_places_are_compared_bar_by_bar_and_only_the_bars_with_other_notes_differ()
    {
        JsonElement compared = Call(_facade, "places.compare", """{"first": {"onset": 0, "end": 2880}, "second": {"onset": 2880, "end": 5760}}""");

        (int? First, int? Second, bool Same)[] bars = [.. compared.GetProperty("bars").EnumerateArray().Select(static bar =>
            ((int?)bar.GetProperty("first").GetInt32(), (int?)bar.GetProperty("second").GetInt32(), bar.GetProperty("same").GetBoolean()))];
        Assert.Equal([(0, 4, true), (1, 5, true), (2, 6, true), (3, 7, false), (4, 8, false)], bars);
        Assert.Equal(3, compared.GetProperty("same").GetInt32());

        // A place beside itself is the same throughout; the longer place's last bars have no partner.
        JsonElement itself = Call(_facade, "places.compare", """{"first": {"onset": 240, "end": 1680}, "second": {"onset": 240, "end": 1680}}""");
        Assert.All(itself.GetProperty("bars").EnumerateArray(), static bar => Assert.True(bar.GetProperty("same").GetBoolean()));
        JsonElement longer = Call(_facade, "places.compare", """{"first": {"onset": 240, "end": 960}, "second": {"onset": 240, "end": 1680}}""");
        Assert.Equal(JsonValueKind.Null, longer.GetProperty("bars")[1].GetProperty("first").ValueKind);
        Assert.False(longer.GetProperty("bars")[1].GetProperty("same").GetBoolean());

        Assert.Equal("badRequest", Error(_facade, "places.compare", """{"first": {"onset": 0, "end": 2880}}"""));
        Assert.Equal("badRequest", Error(_facade, "places.compare", $$"""{"first": {"onset": 0, "end": 2880}, "second": {"onset": 0, "end": {{End + 720}} } }"""));
    }

    /// <summary>The start of a phrase as a small line of notes (brief 4.3.18): the excerpt's top staff alone, with its clef and metre.</summary>
    [Fact]
    public void Notation_writes_the_top_staff_alone_when_asked()
    {
        JsonElement both = Call(_facade, "notation", """{"bars": {"first": 5, "last": 6}}""");
        JsonElement top = Call(_facade, "notation", """{"bars": {"first": 5, "last": 6}, "staff": "top"}""");

        Assert.Equal(2, both.GetProperty("staves").GetArrayLength());
        JsonElement staff = Assert.Single(top.GetProperty("staves").EnumerateArray());
        Assert.Equal(both.GetProperty("staves")[0].GetRawText(), staff.GetRawText());
        string mei = top.GetProperty("mei").GetString()!;
        Assert.Contains("<staffDef", mei, StringComparison.Ordinal);
        Assert.DoesNotContain("n=\"2\"", mei[mei.IndexOf("<staffGrp", StringComparison.Ordinal)..mei.IndexOf("</staffGrp>", StringComparison.Ordinal)], StringComparison.Ordinal);
        Assert.Contains("meter.count=\"3\"", mei, StringComparison.Ordinal);
        Assert.Equal("badRequest", Error(_facade, "notation", """{"staff": "bottom"}"""));
    }
}